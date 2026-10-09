import 'dart:async';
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

  Future<void> start() async {
    _wantConnected = true;
    await _scanAndConnect();
  }

  Future<void> _scanAndConnect() async {
    try {
      if (!await requestBlePermissions()) throw 'Permission denied';

      if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
        await FlutterBluePlus.turnOn();
      }

      _status.add(WatchStatus.scanning);

      // Start unfiltered scan
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 10),
      );

      // Match HealthSync Watch by device name OR by advertised Service UUID
      final ScanResult result = await FlutterBluePlus.scanResults
          .expand((list) => list)
          .firstWhere(
            (r) =>
        r.device.platformName == 'HealthSync Watch' ||
            r.advertisementData.advName == 'HealthSync Watch' ||
            r.advertisementData.serviceUuids.contains(BleConfig.serviceUuid),
      )
          .timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw 'HealthSync Watch not found in BLE scan results',
      );

      await FlutterBluePlus.stopScan();

      _device = result.device;
      debugPrint('Target device identified: ${_device!.remoteId} (${_device!.platformName})');

      _status.add(WatchStatus.connecting);

      await _device!.connect(
        license: License.nonprofit,
        autoConnect: false,
      );

      // Request larger MTU size for optimal telemetry throughput
      try {
        await _device!.requestMtu(512);
      } catch (e) {
        debugPrint('MTU request ignored/failed: $e');
      }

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
    }
  }

  // Runs after EVERY (re)connect: services must be rediscovered.
  Future<void> _setup(BluetoothDevice d) async {
    final services = await d.discoverServices();

    // Log all discovered services for easy debugging in console
    debugPrint('Discovered ${services.length} GATT services:');
    for (final s in services) {
      debugPrint(' -> Service: ${s.uuid}');
    }

    final matches =
    services.where((s) => s.uuid == BleConfig.serviceUuid).toList();

    if (matches.isEmpty) {
      throw 'Service ${BleConfig.serviceUuid} not found on ${_device!.remoteId}';
    }

    final service = matches.first;

    for (final h in handlers) {
      final found =
      service.characteristics.where((c) => c.uuid == h.uuid).toList();
      if (found.isEmpty) {
        debugPrint('Characteristic ${h.uuid} missing on service, skipped');
        continue;
      }
      final c = found.first;
      await c.setNotifyValue(true);
      d.cancelWhenDisconnected(c.onValueReceived.listen(h.onData));
      debugPrint('Subscribed to characteristic notifications: ${h.uuid}');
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