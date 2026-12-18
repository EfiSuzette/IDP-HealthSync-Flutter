import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:provider/provider.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import 'data/ble_sensor_repository.dart';
import 'data/health_context.dart';
import 'data/mock_sensor_repository.dart';
import 'data/sensor_repository.dart';
import 'services/background_service.dart';
import 'services/sos_alert_service.dart';
import 'ai/gemma_assistant_service.dart';
import 'ai/model_download_service.dart';
import 'ui/dashboard_screen.dart';

// flutter run                              -> mock data
// flutter run --dart-define=USE_MOCK=false -> real watch
// flutter build apk --release --split-per-abi --dart-define=USE_MOCK=false -> real watch
const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  BackgroundService.init();
  await SosNotifier.init();

  // Register LiteRT-LM once before any screen tries to load Gemma.
  try {
    await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
  } catch (error) {
    // Keep the watch dashboard available even if the optional AI runtime fails.
    debugPrint('LiteRT-LM initialization failed: $error');
  }

  // Start or recover the large model transfer before the assistant is opened.
  final modelDownloads = ModelDownloadService.instance;
  unawaited(modelDownloads.ensureModelDownloaded());

  runApp(
    MultiProvider(
      providers: [
        Provider<SensorRepository>(
          create: (_) =>
              useMock ? MockSensorRepository() : BleSensorRepository(),
        ),
        ChangeNotifierProvider<HealthContext>(
          // Subscribe at startup so the assistant has the latest live readings.
          lazy: false,
          create: (context) => HealthContext(context.read<SensorRepository>()),
        ),
        Provider<ModelDownloadService>.value(value: modelDownloads),
        ChangeNotifierProvider<GemmaAssistantService>(
          create: (context) =>
              GemmaAssistantService(context.read<ModelDownloadService>()),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smartwatch',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const DashboardScreen(),
    );
  }
}
