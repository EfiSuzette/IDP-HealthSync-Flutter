import 'dart:typed_data';
import '../models/sensor_data.dart';

const kSensorPacketLength = 20;

int _u24le(ByteData b, int o) =>
    b.getUint8(o) | (b.getUint8(o + 1) << 8) | (b.getUint8(o + 2) << 16);

SensorData parseSensorPacket(List<int> bytes) {
  if (bytes.length != kSensorPacketLength) {
    throw FormatException(
        'Expected $kSensorPacketLength bytes, got ${bytes.length}');
  }
  final b = ByteData.sublistView(Uint8List.fromList(bytes));
  const e = Endian.little;
  return SensorData(
    ir: _u24le(b, 0),
    red: _u24le(b, 3),
    temperature: b.getInt16(6, e) / 100.0,
    ax: b.getInt16(8, e).toDouble(),
    ay: b.getInt16(10, e).toDouble(),
    az: b.getInt16(12, e).toDouble(),
    gx: b.getInt16(14, e) / 100.0,
    gy: b.getInt16(16, e) / 100.0,
    gz: b.getInt16(18, e) / 100.0,
  );
}
