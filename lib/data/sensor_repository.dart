import '../models/sensor_data.dart';

abstract class SensorRepository {
  Stream<SensorData> get sensorStream;
  Stream<WatchStatus> get status;
  Future<void> connect();
  Future<void> disconnect();
}