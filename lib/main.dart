import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:provider/provider.dart';
import 'data/ble_sensor_repository.dart';
import 'data/mock_sensor_repository.dart';
import 'data/sensor_repository.dart';
import 'services/background_service.dart';
import 'services/sos_alert_service.dart';
import 'ui/dashboard_screen.dart';

// flutter run                              -> mock data
// flutter run --dart-define=USE_MOCK=false -> real watch
const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();
  BackgroundService.init();
  await SosNotifier.init();

  runApp(
    Provider<SensorRepository>(
      create: (_) => useMock ? MockSensorRepository() : BleSensorRepository(),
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