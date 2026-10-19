import 'package:flutter_test/flutter_test.dart';
import 'package:smartwatch_app/ble/step_packet_parser.dart';

void main() {
  test('decodes watch team examples', () {
    expect(parseStepCount([0x00, 0x00, 0x00, 0x00]), 0);
    expect(parseStepCount([0x01, 0x00, 0x00, 0x00]), 1);
    expect(parseStepCount([0x0A, 0x00, 0x00, 0x00]), 10);
    expect(parseStepCount([0x64, 0x00, 0x00, 0x00]), 100);
  });

  test('is little-endian across bytes', () {
    expect(parseStepCount([0x00, 0x01, 0x00, 0x00]), 256);
  });

  test('rejects wrong length', () {
    expect(() => parseStepCount([1, 2]), throwsFormatException);
  });
}