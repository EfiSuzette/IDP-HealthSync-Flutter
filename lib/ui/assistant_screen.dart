import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ai/gemma_assistant_service.dart';
import '../ai/model_download_service.dart';
import '../ai/moonshine_voice_service.dart';
import '../data/health_context.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scrollController = ScrollController();
  final MoonshineVoiceService _voiceService = MoonshineVoiceService();
  bool _isListening = false;
  bool _isTranscribing = false;
  String _voiceProgress = 'Preparing offline voice input…';
  String _voicePrefix = '';
  String? _voiceError;

  @override
  void dispose() {
    unawaited(_voiceService.dispose());
    _input.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assistant = context.watch<GemmaAssistantService>();
    final modelDownloads = context.read<ModelDownloadService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Health assistant'),
        actions: [
          IconButton(
            tooltip: 'Clear conversation',
            onPressed: assistant.messages.isEmpty || assistant.isBusy
                ? null
                : () => assistant.clearConversation(),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(
        child: ValueListenableBuilder<ModelDownloadSnapshot>(
          valueListenable: modelDownloads.status,
          builder: (context, download, _) {
            if (download.phase == ModelDownloadPhase.failed) {
              return _downloadErrorView(modelDownloads, download);
            }
            if (download.phase == ModelDownloadPhase.downloading) {
              return _downloadView(download);
            }
            if (download.phase == ModelDownloadPhase.checking ||
                download.phase == ModelDownloadPhase.installing ||
                assistant.state == GemmaAssistantState.idle ||
                assistant.state == GemmaAssistantState.checkingModel ||
                assistant.state == GemmaAssistantState.loading) {
              return _loadingView(assistant, download);
            }
            if (assistant.state == GemmaAssistantState.error) {
              return _errorView(assistant);
            }
            return _chatView(assistant);
          },
        ),
      ),
    );
  }

  Widget _loadingView(
    GemmaAssistantService assistant,
    ModelDownloadSnapshot download,
  ) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text(
          download.phase == ModelDownloadPhase.installing
              ? 'Installing Gemma on this phone…'
              : assistant.state == GemmaAssistantState.loading
              ? 'Loading Gemma on this phone…'
              : 'Checking for an installed model…',
        ),
      ],
    ),
  );

  Widget _downloadView(ModelDownloadSnapshot download) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Downloading Gemma 4 E2B…'),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: download.progress),
          const SizedBox(height: 8),
          Text('${(download.progress * 100).round()}%'),
          const SizedBox(height: 8),
          const Text(
            'You can leave the app; downloading continues in the background.',
          ),
        ],
      ),
    ),
  );

  Widget _downloadErrorView(
    ModelDownloadService modelDownloads,
    ModelDownloadSnapshot download,
  ) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 44),
          const SizedBox(height: 12),
          Text(download.error ?? 'Gemma could not be downloaded.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => unawaited(modelDownloads.retry()),
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );

  Widget _errorView(GemmaAssistantService assistant) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 44),
          const SizedBox(height: 12),
          Text(assistant.error ?? 'Gemma could not be started.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => assistant.loadInstalledModel(),
            child: const Text('Retry loading'),
          ),
        ],
      ),
    ),
  );

  Widget _chatView(GemmaAssistantService assistant) => Column(
    children: [
      _performancePanel(assistant),
      Expanded(
        child: assistant.messages.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Ask about the latest readings from your connected watch. '
                    'Only the values available in this app session are included.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: assistant.messages.length,
                itemBuilder: (context, index) {
                  final message = assistant.messages[index];
                  return Align(
                    alignment: message.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 340),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: message.isUser
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        message.text.isEmpty && assistant.isBusy
                            ? 'Thinking…'
                            : message.text,
                      ),
                    ),
                  );
                },
              ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(
          'For general information only; this assistant does not diagnose or replace medical care.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12),
        ),
      ),
      if (_isListening || _isTranscribing || _voiceError != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            _isListening
                ? 'Listening… Tap stop when you are finished.'
                : _isTranscribing
                ? _voiceProgress
                : _voiceError!,
            style: _voiceError != null
                ? TextStyle(color: Theme.of(context).colorScheme.error)
                : null,
            textAlign: TextAlign.center,
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                enabled:
                    assistant.state == GemmaAssistantState.ready &&
                    !_isListening &&
                    !_isTranscribing,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(assistant),
                decoration: const InputDecoration(
                  hintText: 'Ask about your readings',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: _isListening ? 'Stop voice input' : 'Start voice input',
              onPressed:
                  assistant.state == GemmaAssistantState.ready &&
                      !_isTranscribing
                  ? () => unawaited(_toggleVoiceInput())
                  : null,
              icon: Icon(_isListening ? Icons.stop : Icons.mic),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: 'Send',
              onPressed:
                  assistant.state == GemmaAssistantState.ready &&
                      !_isListening &&
                      !_isTranscribing
                  ? () => _send(assistant)
                  : null,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _performancePanel(GemmaAssistantService assistant) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Generic Gemma model'),
                const Spacer(),
                Text('Active: ${assistant.activeBackend}'),
              ],
            ),
            if (assistant.lastReplyWasLocalGreeting)
              Text(
                'Greeting answered locally; no model inference used.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else if (assistant.generationDuration != null)
              Text(
                'Last reply: ${_seconds(assistant.firstTokenLatency)} to first text · '
                '${_seconds(assistant.generationDuration)} total · '
                '${assistant.tokensPerSecond?.toStringAsFixed(1) ?? '0'} tokens/s '
                '(${assistant.lastGeneratedTokens} tokens)',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              Text(
                'GPU is preferred; active backend is reported by the runtime.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    ),
  );

  String _seconds(Duration? duration) => duration == null
      ? '--'
      : '${(duration.inMilliseconds / 1000).toStringAsFixed(1)}s';

  Future<void> _toggleVoiceInput() async {
    if (_isListening) {
      setState(() {
        _isListening = false;
        _isTranscribing = true;
        _voiceProgress = 'Transcribing on this phone…';
        _voiceError = null;
      });
      try {
        final transcript = (await _voiceService.stopRecordingAndTranscribe())
            .trim();
        if (!mounted) return;
        if (transcript.isEmpty) {
          setState(() => _voiceError = 'No speech was recognized. Try again.');
        } else {
          final text = _voicePrefix.isEmpty
              ? transcript
              : '$_voicePrefix $transcript';
          _input.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
        }
      } catch (error) {
        if (mounted) setState(() => _voiceError = 'Voice input error: $error');
      } finally {
        if (mounted) setState(() => _isTranscribing = false);
      }
      return;
    }

    setState(() {
      _voiceError = null;
      _isTranscribing = true;
      _voiceProgress = 'Preparing offline voice input…';
    });
    try {
      _voicePrefix = _input.text.trim();
      await _voiceService.startRecording();
      if (mounted) setState(() => _isListening = true);
    } catch (error) {
      if (mounted) {
        setState(() => _voiceError = 'Could not start voice input: $error');
      }
    } finally {
      if (mounted) setState(() => _isTranscribing = false);
    }
  }

  void _send(GemmaAssistantService assistant) {
    final question = _input.text.trim();
    if (question.isEmpty || assistant.state != GemmaAssistantState.ready) {
      return;
    }
    _input.clear();
    final snapshot = context.read<HealthContext>().promptSnapshot();
    unawaited(assistant.sendMessage(question, snapshot));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }
}
