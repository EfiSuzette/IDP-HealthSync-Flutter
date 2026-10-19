import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BleConfig {
  static const deviceName = 'HealthSync Watch';

  static final serviceUuid = Guid('4fafc201-1fb5-459e-8fcc-c5c9c331914b');
  static final sensorCharUuid = Guid('beb5483e-36e1-4688-b7f5-ea07361b26a8'); // READ + NOTIFY, 20 bytes, ~200 ms
  static final stepCharUuid = Guid('4fafc202-1fb5-459e-8fcc-c5c9c331914b'); // READ + NOTIFY, uint32 LE

  // Not finalized by the Watch Team yet.
  static final Guid? audioCharUuid = null;
}