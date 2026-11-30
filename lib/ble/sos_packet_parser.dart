/// 1 byte: 0 = SOS inactive, 1 = SOS active.
bool parseSosState(List<int> data) {
  if (data.length != 1) {
    throw FormatException('Expected 1 byte, received ${data.length}');
  }
  switch (data[0]) {
    case 0:
      return false;
    case 1:
      return true;
    default:
      throw FormatException('Invalid SOS value ${data[0]}');
  }
}