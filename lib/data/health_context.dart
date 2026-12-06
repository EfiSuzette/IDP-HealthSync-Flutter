import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/sensor_data.dart';
import 'sensor_repository.dart';

/// Keeps only the latest smartwatch values in memory for the live dashboard
/// and assistant prompt. Historical readings are deliberately not persisted.
class HealthContext extends ChangeNotifier {
  HealthContext(SensorRepository repository) {
    _subscriptions.add(repository.sensorStream.listen((reading) {
      latestSensor = reading;
      notifyListeners();
    }));
    _subscriptions.add(repository.stepStream.listen((value) {
      latestSteps = value;
      stepsReceivedAt = DateTime.now();
      notifyListeners();
    }));
    _subscriptions.add(repository.sosStream.listen((value) {
      sosActive = value;
      notifyListeners();
    }));
    _subscriptions.add(repository.status.listen((value) {
      watchStatus = value;
      notifyListeners();
    }));
  }

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  SensorData? latestSensor;
  int? latestSteps;
  DateTime? stepsReceivedAt;
  bool? sosActive;
  WatchStatus watchStatus = WatchStatus.disconnected;

  /// Formats one point-in-time snapshot when the user sends a message.
  String promptSnapshot() {
    final sensor = latestSensor;
    final lines = <String>[
      'Watch connection: ${watchStatus.name}.',
    ];

    if (sensor == null) {
      lines.add('No sensor packet has arrived during this app session.');
    } else {
      final age = DateTime.now().difference(sensor.receivedAt);
      lines.add('Sensor packet time: ${sensor.receivedAt.toLocal().toIso8601String()} '
          '(${_ageLabel(age)} old).');
      lines.add('Heart rate: ${sensor.heartRate == null ? 'no valid value' : '${sensor.heartRate} bpm'}.');
      lines.add(
        'SpO2: ${sensor.spo2 == null ? 'no valid value' : '${sensor.spo2}%'}.',
      );
      lines.add('Temperature: ${sensor.temperature.toStringAsFixed(2)} °C.');
      final motionMagnitude = sqrt(
        sensor.ax * sensor.ax + sensor.ay * sensor.ay + sensor.az * sensor.az,
      );
      lines.add('Accelerometer magnitude: ${motionMagnitude.toStringAsFixed(2)} g.');
    }

    if (latestSteps == null) {
      lines.add('Steps: no value received during this app session.');
    } else {
      final age = stepsReceivedAt == null
          ? ''
          : ' (${_ageLabel(DateTime.now().difference(stepsReceivedAt!))} old)';
      lines.add('Cumulative steps: $latestSteps$age.');
    }
    lines.add('SOS alert: ${sosActive == null ? 'status unknown' : sosActive! ? 'active' : 'not active'}.');

    return lines.join('\n');
  }

  String _ageLabel(Duration age) {
    if (age.inSeconds < 60) return '${age.inSeconds} seconds';
    if (age.inMinutes < 60) return '${age.inMinutes} minutes';
    return '${age.inHours} hours';
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
