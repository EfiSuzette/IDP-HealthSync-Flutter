import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/ble_config.dart';
import 'characteristic_handler.dart';
import 'voice_packet_parser.dart';

class VoiceHandler implements CharacteristicHandler {
  final _ctrl = StreamController<VoiceMessage>.broadcast();
  Stream<VoiceMessage> get stream => _ctrl.stream;

  @override
  Guid get uuid => BleConfig.voiceCharUuid;

  // Notify only: never read on connect, a stale value would look like new input.
  @override
  bool get readOnConnect => false;

  @override
  void onData(List<int> bytes) {
    try {
      final msg = parseVoiceMessage(bytes);
      if (msg != null) _ctrl.add(msg);
    } catch (e) {
      debugPrint('Bad voice packet (${bytes.length} bytes): $e');
    }
  }

  @override
  void dispose() => _ctrl.close();
}