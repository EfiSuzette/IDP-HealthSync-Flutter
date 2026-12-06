import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

enum GemmaAssistantState {
  idle,
  checkingModel,
  modelMissing,
  downloading,
  loading,
  ready,
  generating,
  error,
}

class AssistantChatMessage {
  AssistantChatMessage({required this.isUser, required this.text});

  final bool isUser;
  String text;
}

/// Owns the on-device Gemma model and the current, in-memory chat session.
class GemmaAssistantService extends ChangeNotifier {
  static const int _contextTokens = 2048;
  // Short replies reduce decode time on mobile; users can ask follow-ups.
  static const int _replyTokens = 96;
  static final RegExp _healthTerms = RegExp(
    r'\b(health|watch|sensor|reading|heart(?:\s+rate)?|pulse|spo2|oxygen|'
    r'temperature|steps?|sos|accelerometer|vitals?)\b',
    caseSensitive: false,
  );
  static final RegExp _greetingOnly = RegExp(
    r'^(hi|hello|hey|hiya|yo|good morning|good afternoon|good evening)[!,. ]*$',
    caseSensitive: false,
  );
  static const String _systemInstruction = '''
You are a concise informational wellness assistant. Answer in at most three short sentences unless the user asks for detail.
For health questions, use only the supplied smartwatch readings and timestamps; say when data is missing or old.
Do not diagnose or replace professional care. For severe symptoms or emergencies, advise contacting local emergency services.
''';

  InferenceModel? _model;
  InferenceChat? _chat;
  final List<AssistantChatMessage> _messages = [];

  GemmaAssistantState state = GemmaAssistantState.idle;
  double downloadProgress = 0;
  String? error;
  Duration? firstTokenLatency;
  Duration? generationDuration;
  double? tokensPerSecond;
  int lastGeneratedTokens = 0;
  bool lastReplyWasLocalGreeting = false;
  bool _lastTurnUsedHealthContext = false;

  String get activeBackend =>
      _model?.activeBackend?.toString().split('.').last ?? 'unknown';

  List<AssistantChatMessage> get messages => List.unmodifiable(_messages);
  bool get isBusy =>
      state == GemmaAssistantState.checkingModel ||
      state == GemmaAssistantState.downloading ||
      state == GemmaAssistantState.loading ||
      state == GemmaAssistantState.generating;

  /// Check the installed model and load it only when the assistant is opened.
  Future<void> loadInstalledModel() async {
    if (state == GemmaAssistantState.ready || isBusy) return;
    state = GemmaAssistantState.checkingModel;
    error = null;
    notifyListeners();
    // Remove the incompatible GPU Artisan download so the generic model can be selected.
    try {
      await FlutterEdgeAi.uninstallModel(
        LiteRtLmModels.gemma4E2bIt.gpu.file.installFilename,
      );
    } catch (_) {
      // No old GPU Artisan file is installed; continue with the generic model.
    }
    await _openModel();
  }

  Future<void> _openModel() async {
    state = GemmaAssistantState.loading;
    notifyListeners();
    try {
      _model = await FlutterEdgeAi.getActiveModel(
        maxTokens: _contextTokens,
        // Prefer GPU based on the earlier device test; the generic model can fall back.
        preferredBackend: PreferredBackend.gpu,
      );
      _chat = await _model!.openChat(
        systemInstruction: _systemInstruction,
        maxOutputTokens: _replyTokens,
      );
      state = GemmaAssistantState.ready;
      error = null;
    } on NoActiveModelError {
      await _closeModelHandles();
      state = GemmaAssistantState.modelMissing;
    } catch (e) {
      await _closeModelHandles();
      state = GemmaAssistantState.error;
      error = 'Could not load Gemma: $e';
    }
    notifyListeners();
  }

  /// Downloads the catalog-pinned Gemma 4 E2B build and opens a chat session.
  Future<void> downloadAndLoadModel() async {
    if (isBusy) return;
    state = GemmaAssistantState.downloading;
    downloadProgress = 0;
    error = null;
    notifyListeners();
    try {
      await FlutterEdgeAi.installModelFromCatalog(
        // Use the generic artifact because GPU Artisan failed on the test phone.
        LiteRtLmModels.gemma4E2bIt.generic,
      ).withProgress((percent) {
        downloadProgress = (percent / 100).clamp(0.0, 1.0).toDouble();
        notifyListeners();
      }).install();
      await _openModel();
    } catch (e) {
      state = GemmaAssistantState.error;
      error = 'Model download failed: $e';
      notifyListeners();
    }
  }

  /// Adds a single health snapshot to this turn, then streams the answer.
  Future<void> sendMessage(String question, String healthSnapshot) async {
    final chat = _chat;
    if (chat == null || state != GemmaAssistantState.ready || question.trim().isEmpty) {
      return;
    }

    final userText = question.trim();
    _messages.add(AssistantChatMessage(isUser: true, text: userText));

    // A greeting does not need model inference or any smartwatch data.
    if (_greetingOnly.hasMatch(userText)) {
      _messages.add(AssistantChatMessage(
        isUser: false,
        text: 'Hi! I can help with your smartwatch readings. What would you like to know?',
      ));
      lastReplyWasLocalGreeting = true;
      _lastTurnUsedHealthContext = false;
      notifyListeners();
      return;
    }

    final answer = AssistantChatMessage(isUser: false, text: '');
    _messages.add(answer);
    lastReplyWasLocalGreeting = false;
    firstTokenLatency = null;
    generationDuration = null;
    tokensPerSecond = null;
    lastGeneratedTokens = 0;
    state = GemmaAssistantState.generating;
    error = null;
    notifyListeners();

    // Include readings only for health questions and short follow-ups to them.
    final isHealthQuestion = _healthTerms.hasMatch(userText);
    final isHealthFollowUp = _lastTurnUsedHealthContext &&
        userText.split(RegExp(r'\s+')).length <= 6;
    final includeHealthSnapshot = isHealthQuestion || isHealthFollowUp;
    _lastTurnUsedHealthContext = includeHealthSnapshot;
    final prompt = includeHealthSnapshot
        ? 'Smartwatch readings for this question:\n$healthSnapshot\n\n$userText'
        : userText;

    // Track inference separately from chat rendering to identify backend speed.
    final generationClock = Stopwatch()..start();
    Timer? uiUpdateTimer;
    var tokenCount = 0;
    void scheduleUiUpdate() {
      if (uiUpdateTimer?.isActive ?? false) return;
      uiUpdateTimer = Timer(const Duration(milliseconds: 60), notifyListeners);
    }

    try {
      await chat.addQueryChunk(Message.text(text: prompt, isUser: true));
      await for (final response in chat.generateChatResponseAsync()) {
        if (response is TextResponse) {
          firstTokenLatency ??= generationClock.elapsed;
          tokenCount++;
          answer.text += response.token;
          scheduleUiUpdate();
        }
      }
      if (answer.text.isEmpty) answer.text = 'No text response was generated.';
    } catch (e) {
      answer.text = 'Could not generate a response: $e';
    } finally {
      uiUpdateTimer?.cancel();
      generationClock.stop();
      lastGeneratedTokens = tokenCount;
      generationDuration = generationClock.elapsed;
      tokensPerSecond = generationClock.elapsedMilliseconds == 0
          ? 0
          : tokenCount / (generationClock.elapsedMilliseconds / 1000);
      state = GemmaAssistantState.ready;
      notifyListeners();
    }
  }

  Future<void> clearConversation() async {
    if (state == GemmaAssistantState.generating) return;
    await _chat?.clearHistory();
    _messages.clear();
    _lastTurnUsedHealthContext = false;
    firstTokenLatency = null;
    generationDuration = null;
    tokensPerSecond = null;
    lastGeneratedTokens = 0;
    lastReplyWasLocalGreeting = false;
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_closeModelHandles());
    super.dispose();
  }

  Future<void> _closeModelHandles() async {
    final chat = _chat;
    final model = _model;
    _chat = null;
    _model = null;
    if (chat != null) await chat.close();
    if (model != null) await model.close();
  }
}
