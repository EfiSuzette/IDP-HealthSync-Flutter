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
  static const int _replyTokens = 384;
  static const String _systemInstruction = '''
You are an informational wellness assistant using readings from a consumer smartwatch.
Use only the supplied readings and their timestamps; say when a value is missing or old.
Do not diagnose, claim that a reading proves a condition, or replace professional care.
Explain uncertainty plainly and suggest contacting a qualified clinician for health concerns.
If the user describes an emergency or severe symptoms, tell them to contact local emergency services.
''';

  InferenceModel? _model;
  InferenceChat? _chat;
  final List<AssistantChatMessage> _messages = [];

  GemmaAssistantState state = GemmaAssistantState.idle;
  double downloadProgress = 0;
  String? error;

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
    await _openModel();
  }

  Future<void> _openModel() async {
    state = GemmaAssistantState.loading;
    notifyListeners();
    try {
      _model = await FlutterEdgeAi.getActiveModel(maxTokens: _contextTokens);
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
    final answer = AssistantChatMessage(isUser: false, text: '');
    _messages.add(answer);
    state = GemmaAssistantState.generating;
    error = null;
    notifyListeners();

    final prompt = '''
Smartwatch snapshot supplied by the app for this turn:
$healthSnapshot

User question:
$userText
''';

    try {
      await chat.addQueryChunk(Message.text(text: prompt, isUser: true));
      await for (final response in chat.generateChatResponseAsync()) {
        if (response is TextResponse) {
          answer.text += response.token;
          notifyListeners();
        }
      }
      if (answer.text.isEmpty) answer.text = 'No text response was generated.';
    } catch (e) {
      answer.text = 'Could not generate a response: $e';
    } finally {
      state = GemmaAssistantState.ready;
      notifyListeners();
    }
  }

  Future<void> clearConversation() async {
    if (state == GemmaAssistantState.generating) return;
    await _chat?.clearHistory();
    _messages.clear();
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
