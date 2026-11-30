import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../core/ble_config.dart';
import '../models/sensor_data.dart';
import 'characteristic_handler.dart';
import 'permissions.dart';

class BleManager {
  BleManager(this.handlers);
  final List<CharacteristicHandler> handlers;

  final _status = StreamController<WatchStatus>.broadcast();
  Stream<WatchStatus> get status => _status.stream;

  BluetoothDevice? _device;
  StreamSubscription? _connSub;
  bool _wantConnected = false;
  bool _retryPending = false;
  bool _busy = false;

  Future<void> start() async {
    _wantConnected = true;
    await _scanAndConnect();
  }

  Future<void> _scanAndConnect() async {
    if (_busy) return;
    _busy = true;
    try {
      if (!await requestBlePermissions()) throw 'Permission denied';

      if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
        await FlutterBluePlus.turnOn();
      }

      _status.add(WatchStatus.scanning);

      // Unfiltered scan; match in software by name OR service UUID.
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));

      final ScanResult result = await FlutterBluePlus.scanResults
          .expand((list) => list)
          .firstWhere((r) =>
              r.device.platformName == BleConfig.deviceName ||
              r.advertisementData.advName == BleConfig.deviceName ||
              r.advertisementData.serviceUuids
                  .any((u) => sameUuid(u, BleConfig.serviceUuid)))
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw 'HealthSync Watch not found in scan',
          );
      await FlutterBluePlus.stopScan();

      _device = result.device;
      _status.add(WatchStatus.connecting);
      await _device!.connect(license: License.free, autoConnect: false);
      try {
        await _device!.requestMtu(512);
      } catch (_) {}
      await _setup(_device!);
      _status.add(WatchStatus.connected);

      await _connSub?.cancel();
      _connSub = _device!.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected && _wantConnected) {
          _status.add(WatchStatus.reconnecting);
          _scheduleRetry();
        }
      });
    } catch (e) {
      debugPrint('BLE error: $e');
      await FlutterBluePlus.stopScan();
      _status.add(_wantConnected
          ? WatchStatus.reconnecting
          : WatchStatus.disconnected);
      _scheduleRetry();
    } finally {
      _busy = false;
    }
  }

  // Runs after EVERY (re)connect: services must be rediscovered.
  Future<void> _setup(BluetoothDevice d) async {
    final services = await d.discoverServices();
    for (final s in services) {
      debugPrint('Service found: ${s.uuid}');
    }
    if (!services.any((s) => sameUuid(s.uuid, BleConfig.serviceUuid))) {
      throw 'Service not found';
    }

    // Search every service, in case new characteristics live in another one.
    final allChars = [for (final s in services) ...s.characteristics];

    for (final h in handlers) {
      final found = allChars.where((c) => sameUuid(c.uuid, h.uuid)).toList();
      if (found.isEmpty) {
        debugPrint('Characteristic ${h.uuid} missing, skipped');
        continue;
      }
      final c = found.first;

      // Tied to this connection, so reconnecting never stacks listeners.
      d.cancelWhenDisconnected(c.onValueReceived.listen(h.onData));
      await c.setNotifyValue(true);
      debugPrint('Subscribed to ${c.uuid}');

      if (h.readOnConnect && c.properties.read) {
        try {
          h.onData(await c.read());
        } catch (e) {
          debugPrint('Initial read failed for ${c.uuid}: $e');
        }
      }
    }

    // Time sync runs in the background so it never delays "connected".
    final timeChars =
        allChars.where((c) => sameUuid(c.uuid, BleConfig.timeSyncCharUuid));
    if (timeChars.isEmpty) {
      debugPrint('Time sync characteristic missing, skipped');
    } else {
      unawaited(_syncTime(d, timeChars.first));
    }
  }

  /// Writes Unix epoch milliseconds (UTC) as uint64 little-endian, with response.
  Future<void> _syncTime(BluetoothDevice d, BluetoothCharacteristic c) async {
    for (var attempt = 1; attempt <= 3; attempt++) {
      if (!d.isConnected) return;
      try {
        final bd = ByteData(8)
          ..setUint64(0, DateTime.now().toUtc().millisecondsSinceEpoch,
              Endian.little);
        await c.write(bd.buffer.asUint8List(), withoutResponse: false);
        debugPrint('Time sync OK (attempt $attempt)');
        return;
      } catch (e) {
        debugPrint('Time sync failed (attempt $attempt): $e');
        await Future.delayed(const Duration(seconds: 1));
      }
    }
  }

  void _scheduleRetry() {
    if (!_wantConnected || _retryPending) return;
    _retryPending = true;
    Future.delayed(const Duration(seconds: 3), () {
      _retryPending = false;
      if (_wantConnected) _scanAndConnect();
    });
  }

  Future<void> stop() async {
    _wantConnected = false;
    await _connSub?.cancel();
    await _device?.disconnect();
    _status.add(WatchStatus.disconnected);
  }
}