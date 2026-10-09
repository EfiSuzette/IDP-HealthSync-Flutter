import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BleConfig {
  // Service UUID (Reversed byte-order)
  static final serviceUuid = Guid('4b9131c3-c9c5-cc8f-9e45-b51f01c2af4f');

  // Sensor Telemetry Characteristic UUID (Reversed byte-order)
  static final sensorCharUuid = Guid('a8261b36-07ea-f5b7-8846-e1363e48b5be');

  static final Guid? audioCharUuid = null;
}