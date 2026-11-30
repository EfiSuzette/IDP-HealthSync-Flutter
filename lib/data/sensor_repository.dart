import '../ble/voice_packet_parser.dart';
import '../models/sensor_data.dart';

abstract class SensorRepository {
  Stream<SensorData> get sensorStream;
  Stream<int> get stepStream; // cumulative step count
  Stream<bool> get sosStream; // true = SOS active
  Stream<VoiceMessage> get voiceStream; // one event per notification
  Stream<WatchStatus> get status;
  Future<void> connect();
  Future<void> disconnect();
}