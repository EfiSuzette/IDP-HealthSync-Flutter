import 'package:flutter_blue_plus/flutter_blue_plus.dart';

abstract class CharacteristicHandler {
  Guid get uuid;
  void onData(List<int> bytes);
  void dispose();
}