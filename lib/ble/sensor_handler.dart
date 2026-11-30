import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/ble_config.dart';
import '../models/sensor_data.dart';
import 'characteristic_handler.dart';
import 'sensor_packet_parser.dart';

class SensorHandler implements CharacteristicHandler {
  final _ctrl = StreamController<SensorData>.broadcast();
  Stream<SensorData> get stream => _ctrl.stream;

  @override bool get readOnConnect => true;

  @override
  Guid get uuid => BleConfig.sensorCharUuid;

  @override
  void onData(List<int> bytes) {
    try {
      _ctrl.add(parseSensorPacket(bytes));
    } catch (e) {
      debugPrint('Bad sensor packet (${bytes.length} bytes): $e');
    }
  }

  @override
  void dispose() => _ctrl.close();
}