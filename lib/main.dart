import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data/ble_sensor_repository.dart';
import 'data/mock_sensor_repository.dart';
import 'data/sensor_repository.dart';
import 'ui/dashboard_screen.dart';

// flutter run                              -> mock data
// flutter run --dart-define=USE_MOCK=false -> real watch
const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);

void main() {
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