import 'package:permission_handler/permission_handler.dart';

Future<bool> requestBlePermissions() async {
  final statuses = await [
    Permission.bluetoothScan,
    Permission.bluetoothConnect,
    Permission.locationWhenInUse, // needed on Android 11 and below
  ].request();

  final scan = statuses[Permission.bluetoothScan]?.isGranted ?? false;
  final connect = statuses[Permission.bluetoothConnect]?.isGranted ?? false;
  final location = statuses[Permission.locationWhenInUse]?.isGranted ?? false;

  // Android 12+: scan + connect are enough. Android 11 and below: location is needed.
  return (scan && connect) || location;
}