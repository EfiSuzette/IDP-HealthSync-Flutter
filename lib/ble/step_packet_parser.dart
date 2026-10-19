import 'dart:typed_data';

const kStepPacketLength = 4;

int parseStepCount(List<int> data) {
  if (data.length != kStepPacketLength) {
    throw FormatException(
        'Expected $kStepPacketLength bytes, received ${data.length}');
  }
  return ByteData.sublistView(Uint8List.fromList(data))
      .getUint32(0, Endian.little);
}