import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ai/gemma_assistant_service.dart';
import '../data/health_context.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _input = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(context.read<GemmaAssistantService>().loadInstalledModel());
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assistant = context.watch<GemmaAssistantService>();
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
        child: switch (assistant.state) {
          GemmaAssistantState.idle ||
          GemmaAssistantState.checkingModel ||
          GemmaAssistantState.loading => _loadingView(assistant),
          GemmaAssistantState.modelMissing => _modelSetupView(assistant),
          GemmaAssistantState.downloading => _downloadView(assistant),
          GemmaAssistantState.error => _errorView(assistant),
          GemmaAssistantState.ready ||
          GemmaAssistantState.generating => _chatView(assistant),
        },
      ),
    );
  }

  Widget _loadingView(GemmaAssistantService assistant) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(assistant.state == GemmaAssistantState.loading
                ? 'Loading Gemma on this phone…'
                : 'Checking for an installed model…'),
          ],
        ),
      );

  Widget _modelSetupView(GemmaAssistantService assistant) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.download_for_offline_outlined, size: 48),
              const SizedBox(height: 16),
              Text(
                'Download Gemma 4 E2B to use the assistant offline.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'The model is about 2.6 GB. Connect to Wi-Fi and make sure '
                'there is enough free space. Health readings and prompts stay on this phone.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => assistant.downloadAndLoadModel(),
                icon: const Icon(Icons.download),
                label: const Text('Download model'),
              ),
            ],
          ),
        ),
      );

  Widget _downloadView(GemmaAssistantService assistant) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Downloading Gemma 4 E2B…'),
              const SizedBox(height: 16),
              LinearProgressIndicator(value: assistant.downloadProgress),
              const SizedBox(height: 8),
              Text('${(assistant.downloadProgress * 100).round()}%'),
              const SizedBox(height: 8),
              const Text('Keep the app open and connected to the internet.'),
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
              TextButton(
                onPressed: () => assistant.downloadAndLoadModel(),
                child: const Text('Download or reinstall model'),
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
                                : Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(message.text.isEmpty && assistant.isBusy
                              ? 'Thinking…'
                              : message.text),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    enabled: assistant.state == GemmaAssistantState.ready,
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
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: assistant.state == GemmaAssistantState.ready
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

  String _seconds(Duration? duration) =>
      duration == null ? '--' : '${(duration.inMilliseconds / 1000).toStringAsFixed(1)}s';

  void _send(GemmaAssistantService assistant) {
    final question = _input.text.trim();
    if (question.isEmpty || assistant.state != GemmaAssistantState.ready) return;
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
