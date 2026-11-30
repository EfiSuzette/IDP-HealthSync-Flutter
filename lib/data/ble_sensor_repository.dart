import '../ble/ble_manager.dart';
import '../ble/sensor_handler.dart';
import '../ble/sos_handler.dart';
import '../ble/step_handler.dart';
import '../ble/voice_handler.dart';
import '../ble/voice_packet_parser.dart';
import '../models/sensor_data.dart';
import 'sensor_repository.dart';

class BleSensorRepository implements SensorRepository {
  final _sensor = SensorHandler();
  final _step = StepHandler();
  final _sos = SosHandler();
  final _voice = VoiceHandler();

  late final BleManager _manager = BleManager([
    _sensor,
    _step,
    _sos,
    _voice,
  ]);

  @override
  Stream<SensorData> get sensorStream => _sensor.stream;

  @override
  Stream<int> get stepStream => _step.stream;

  @override
  Stream<bool> get sosStream => _sos.stream;

  @override
  Stream<VoiceMessage> get voiceStream => _voice.stream;

  @override
  Stream<WatchStatus> get status => _manager.status;

  @override
  Future<void> connect() => _manager.start();

  @override
  Future<void> disconnect() => _manager.stop();
}