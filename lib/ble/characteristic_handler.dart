import 'package:flutter_blue_plus/flutter_blue_plus.dart';

abstract class CharacteristicHandler {
  Guid get uuid;

  /// Read once right after subscribing (to get the current value).
  bool get readOnConnect;

  void onData(List<int> bytes);
  void dispose();
}