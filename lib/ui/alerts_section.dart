import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../ble/voice_packet_parser.dart';
import '../data/sensor_repository.dart';

class AlertsSection extends StatefulWidget {
  const AlertsSection({super.key});

  @override
  State<AlertsSection> createState() => _AlertsSectionState();
}

class _AlertsSectionState extends State<AlertsSection> {
  StreamSubscription<bool>? _sosSub;
  StreamSubscription<VoiceMessage>? _voiceSub;
  bool sosActive = false;
  final List<String> symptoms = []; // each notification stays separate
  bool sessionDone = false;

  @override
  void initState() {
    super.initState();
    final repo = context.read<SensorRepository>();
    _sosSub = repo.sosStream.listen((a) => setState(() => sosActive = a));
    _voiceSub = repo.voiceStream.listen((m) {
      setState(() {
        if (m.isDone) {
          sessionDone = true;
        } else {
          if (sessionDone) {
            symptoms.clear(); // new session starts
            sessionDone = false;
          }
          symptoms.add(m.text);
        }
      });
    });
  }

  @override
  void dispose() {
    _sosSub?.cancel();
    _voiceSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (sosActive)
          Card(
            color: scheme.error,
            child: ListTile(
              leading: Icon(Icons.warning_amber_rounded,
                  color: scheme.onError, size: 32),
              title: Text('SOS ACTIVE',
                  style: TextStyle(
                      color: scheme.onError, fontWeight: FontWeight.bold)),
              subtitle: Text('The watch has triggered an emergency alert',
                  style: TextStyle(color: scheme.onError)),
            ),
          ),
        if (symptoms.isNotEmpty || sessionDone)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.mic),
                    const SizedBox(width: 8),
                    Text('Voice symptoms',
                        style: Theme.of(context).textTheme.titleMedium),
                    const Spacer(),
                    Text(sessionDone ? 'Session complete' : 'Listening...',
                        style: Theme.of(context).textTheme.bodySmall),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final s in symptoms) Chip(label: Text(s)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}