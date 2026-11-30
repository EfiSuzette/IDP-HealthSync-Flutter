import 'package:flutter_test/flutter_test.dart';
import 'package:smartwatch_app/ble/sos_packet_parser.dart';

void main() {
  test('0 = inactive, 1 = active', () {
    expect(parseSosState([0]), false);
    expect(parseSosState([1]), true);
  });

  test('rejects wrong length or value', () {
    expect(() => parseSosState([]), throwsFormatException);
    expect(() => parseSosState([0, 1]), throwsFormatException);
    expect(() => parseSosState([2]), throwsFormatException);
  });
}