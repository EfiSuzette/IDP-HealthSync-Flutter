import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../ble/permissions.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(_KeepAliveHandler());
}

/// Does no work itself. The foreground service exists to keep the app
/// process (and its BLE connection) alive while in the background.
class _KeepAliveHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}

class BackgroundService {
  static void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'monitoring_service',
        channelName: 'Watch monitoring',
        channelDescription: 'Keeps the connection to your watch running',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
  }

  /// Returns false if a required permission was refused.
  static Future<bool> start() async {
    // Android 14 refuses a "connectedDevice" service unless a Bluetooth
    // permission is already granted, so ask for those first.
    if (!await requestBlePermissions()) return false;

    final notif = await FlutterForegroundTask.checkNotificationPermission();
    if (notif != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    if (await FlutterForegroundTask.isRunningService) return true;
    await FlutterForegroundTask.startService(
      serviceId: 256,
      notificationTitle: 'HealthSync monitoring',
      notificationText: 'Watch connection is running in the background',
      callback: startCallback,
    );
    return true;
  }

  static Future<void> stop() async {
    await FlutterForegroundTask.stopService();
  }
}