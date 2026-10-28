import 'package:flutter_test/flutter_test.dart';
import 'package:smartwatch_app/ble/sensor_packet_parser.dart';

void main() {
  // v2 | HR 72 | SpO2 98 | flags 0x03 | 36.65 C | accel 12/-8/1000 mg | gyro 1.50/-2.50/0.00 | reserved
  final valid = [
    0x02,
    0x48, 0x00,
    0x62,
    0x03,
    0x51, 0x0E,
    0x0C, 0x00, 0xF8, 0xFF, 0xE8, 0x03,
    0x96, 0x00, 0x06, 0xFF, 0x00, 0x00,
    0x00,
  ];

  test('parses v2 packet with both values valid', () {
    final d = parseSensorPacket(valid);
    expect(d.heartRate, 72);
    expect(d.spo2, 98);
    expect(d.temperature, closeTo(36.65, 1e-9));
    expect(d.ax, closeTo(0.012, 1e-9));
    expect(d.ay, closeTo(-0.008, 1e-9));
    expect(d.az, closeTo(1.0, 1e-9));
    expect(d.gx, closeTo(1.5, 1e-9));
    expect(d.gy, closeTo(-2.5, 1e-9));
    expect(d.gz, closeTo(0.0, 1e-9));
  });

  test('HR ignored when bit 0 is clear', () {
    final p = List<int>.from(valid)..[4] = 0x02;
    final d = parseSensorPacket(p);
    expect(d.heartRate, isNull);
    expect(d.spo2, 98);
  });

  test('SpO2 ignored when bit 1 is clear', () {
    final p = List<int>.from(valid)..[4] = 0x01;
    final d = parseSensorPacket(p);
    expect(d.heartRate, 72);
    expect(d.spo2, isNull);
  });

  test('both ignored when flags are 0', () {
    final p = List<int>.from(valid)..[4] = 0x00;
    final d = parseSensorPacket(p);
    expect(d.heartRate, isNull);
    expect(d.spo2, isNull);
  });

  test('rejects wrong version', () {
    final p = List<int>.from(valid)..[0] = 1;
    expect(() => parseSensorPacket(p), throwsFormatException);
  });

  test('rejects wrong length', () {
    expect(() => parseSensorPacket([2, 1, 2]), throwsFormatException);
  });
}