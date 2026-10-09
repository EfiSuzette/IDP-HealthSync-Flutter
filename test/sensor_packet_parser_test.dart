import 'package:flutter_test/flutter_test.dart';
import 'package:smartwatch_app/ble/sensor_packet_parser.dart';

void main() {
  test('parses 20-byte packet', () {
    final bytes = [
      0xA0, 0x86, 0x01, // IR = 100000
      0x50, 0xC3, 0x00, // RED = 50000
      0x51, 0x0E, // temp = 36.65
      0x0C, 0x00, 0xF8, 0xFF, 0xE8, 0x03, // accel 12, -8, 1000
      0x96, 0x00, 0x06, 0xFF, 0x00, 0x00, // gyro 1.50, -2.50, 0.00
    ];
    final d = parseSensorPacket(bytes);
    expect(d.ir, 100000);
    expect(d.red, 50000);
    expect(d.temperature, 36.65);
    expect([d.ax, d.ay, d.az], [12, -8, 1000]);
    expect([d.gx, d.gy, d.gz], [1.5, -2.5, 0.0]);
  });

  test('rejects wrong length', () {
    expect(() => parseSensorPacket([1, 2, 3]), throwsFormatException);
  });
}