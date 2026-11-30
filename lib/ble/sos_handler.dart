import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/ble_config.dart';
import 'characteristic_handler.dart';
import 'sos_packet_parser.dart';

class SosHandler implements CharacteristicHandler {
  final _ctrl = StreamController<bool>.broadcast();
  Stream<bool> get stream => _ctrl.stream;

  @override
  Guid get uuid => BleConfig.sosCharUuid;

  // Notifications only report later changes, so read the state on connect.
  @override
  bool get readOnConnect => true;

  @override
  void onData(List<int> bytes) {
    try {
      _ctrl.add(parseSosState(bytes));
    } catch (e) {
      debugPrint('Bad SOS packet (${bytes.length} bytes): $e');
    }
  }

  @override
  void dispose() => _ctrl.close();
}