import '../ble/ble_manager.dart';
import '../ble/sensor_handler.dart';
import '../models/sensor_data.dart';
import 'sensor_repository.dart';

class BleSensorRepository implements SensorRepository {
  final _sensor = SensorHandler();
  late final BleManager _manager = BleManager([
    _sensor,
    // AudioHandler() goes here once the Watch Team gives the UUID
  ]);

  @override
  Stream<SensorData> get sensorStream => _sensor.stream;

  @override
  Stream<WatchStatus> get status => _manager.status;

  @override
  Future<void> connect() => _manager.start();

  @override
  Future<void> disconnect() => _manager.stop();
}