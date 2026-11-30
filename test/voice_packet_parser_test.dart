import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartwatch_app/ble/voice_packet_parser.dart';

void main() {
  test('decodes each notification independently', () {
    final a = parseVoiceMessage(utf8.encode('Headache'))!;
    final b = parseVoiceMessage(utf8.encode('Nausea'))!;
    expect(a.text, 'Headache');
    expect(b.text, 'Nausea');
    expect(a.isDone, false);
  });

  test('Done is the end-of-session signal', () {
    expect(parseVoiceMessage(utf8.encode('Done'))!.isDone, true);
  });

  test('empty text is ignored', () {
    expect(parseVoiceMessage([]), isNull);
  });

  test('invalid UTF-8 throws', () {
    expect(() => parseVoiceMessage([0xFF, 0xFE]), throwsFormatException);
  });
}