import 'dart:typed_data';
import '../models/sensor_data.dart';

const kSensorPacketLength = 20;
const kSensorPacketVersion = 2;

SensorData parseSensorPacket(List<int> bytes) {
  if (bytes.length != kSensorPacketLength) {
    throw FormatException(
        'Expected $kSensorPacketLength bytes, got ${bytes.length}');
  }
  final b = ByteData.sublistView(Uint8List.fromList(bytes));
  const e = Endian.little;

  final version = b.getUint8(0);
  if (version != kSensorPacketVersion) {
    throw FormatException(
        'Unsupported packet version $version (expected $kSensorPacketVersion)');
  }

  final flags = b.getUint8(4);
  final hrValid = (flags & 0x01) != 0;
  final spo2Valid = (flags & 0x02) != 0;

  return SensorData(
    heartRate: hrValid ? b.getUint16(1, e) : null,
    spo2: spo2Valid ? b.getUint8(3) : null,
    temperature: b.getInt16(5, e) / 100.0,
    ax: b.getInt16(7, e) / 1000.0,
    ay: b.getInt16(9, e) / 1000.0,
    az: b.getInt16(11, e) / 1000.0,
    gx: b.getInt16(13, e) / 100.0,
    gy: b.getInt16(15, e) / 100.0,
    gz: b.getInt16(17, e) / 100.0,
    // byte 19 reserved, ignored
  );
}