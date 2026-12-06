import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../data/sensor_repository.dart';

/// Posts and cancels the SOS alarm notification.
class SosNotifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  // Channel settings are fixed once created. If you change sound or
  // importance later, change this id (e.g. sos_alarm_v2).
  static const _channelId = 'sos_alarm_v1';
  static const _channelName = 'SOS alarm';
  static const _notifId = 911;

  static final _vibration = Int64List.fromList([0, 800, 400, 800]);
  static const _sound = RawResourceAndroidNotificationSound('sos_alarm');

  static Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Emergency alert from the watch',
        importance: Importance.max,
        playSound: true,
        sound: _sound,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        vibrationPattern: _vibration,
      ),
    );

    await android?.requestNotificationsPermission();
    try {
      await android?.requestFullScreenIntentPermission();
    } catch (_) {}
  }

  static Future<void> show() async {
    await _plugin.show(
      id: _notifId,
      title: 'SOS ACTIVE',
      body: 'The watch has triggered an emergency alert',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'Emergency alert from the watch',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
          visibility: NotificationVisibility.public,
          playSound: true,
          sound: _sound,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
          vibrationPattern: _vibration,
          autoCancel: true,
          ongoing: false,
          // 4 = FLAG_INSISTENT: the sound repeats until dismissed or cancelled.
          additionalFlags: Int32List.fromList([4]),
        ),
      ),
    );
  }

  static Future<void> cancel() => _plugin.cancel(id: _notifId);
}

/// Listens to the SOS stream and raises/clears the alarm notification.
class SosAlertService {
  SosAlertService(this._repo);
  final SensorRepository _repo;
  StreamSubscription<bool>? _sub;
  bool _active = false;

  void start() {
    _sub = _repo.sosStream.listen((active) {
      if (active && !_active) {
        _active = true;
        SosNotifier.show();
      } else if (!active && _active) {
        _active = false;
        SosNotifier.cancel();
      }
    });
  }

  void dispose() {
    _sub?.cancel();
  }
}