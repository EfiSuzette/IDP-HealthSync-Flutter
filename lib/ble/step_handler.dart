import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/ble_config.dart';
import 'characteristic_handler.dart';
import 'step_packet_parser.dart';

class StepHandler implements CharacteristicHandler {
  final _ctrl = StreamController<int>.broadcast();
  Stream<int> get stream => _ctrl.stream;

  @override bool get readOnConnect => true;

  @override
  Guid get uuid => BleConfig.stepCharUuid;

  @override
  void onData(List<int> bytes) {
    try {
      _ctrl.add(parseStepCount(bytes));
    } catch (e) {
      debugPrint('Bad step packet (${bytes.length} bytes): $e');
    }
  }

  @override
  void dispose() => _ctrl.close();
}