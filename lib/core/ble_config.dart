import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BleConfig {
  static const deviceName = 'HealthSync Watch';

  // Standard 8-4-4-4-12 form, exactly as nRF Connect displays them.
  static final serviceUuid = Guid('4fafc201-1fb5-459e-8fcc-c5c9c331914b');
  static final sensorCharUuid = Guid('beb5483e-36e1-4688-b7f5-ea07361b26a8');
  static final stepCharUuid = Guid('4fafc202-1fb5-459e-8fcc-c5c9c331914b');

  static final Guid? audioCharUuid = null;
}

/// Reverses the 16 bytes of a UUID (big-endian <-> little-endian).
Guid reverseGuid(Guid g) {
  final hex = g.str128.replaceAll('-', '');
  final pairs = [for (var i = 0; i < 32; i += 2) hex.substring(i, i + 2)];
  final r = pairs.reversed.join();
  return Guid('${r.substring(0, 8)}-${r.substring(8, 12)}-'
      '${r.substring(12, 16)}-${r.substring(16, 20)}-${r.substring(20)}');
}

/// True if [a] equals [b] in either byte order (safety net, harmless to keep).
bool sameUuid(Guid a, Guid b) => a == b || a == reverseGuid(b);