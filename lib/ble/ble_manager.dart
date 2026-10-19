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
  bool _busy = false; // prevents two connect attempts running at once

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
      await FlutterBluePlus.startScan(
        withServices: [BleConfig.serviceUuid],
        timeout: const Duration(seconds: 10),
      );
      final results = await FlutterBluePlus.scanResults
          .firstWhere((l) => l.isNotEmpty)
          .timeout(const Duration(seconds: 10));
      await FlutterBluePlus.stopScan();

      _device = results.first.device;
      _status.add(WatchStatus.connecting);
      await _device!.connect(
        license: License.nonprofit,
        autoConnect: false,
      );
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
    final matches =
        services.where((s) => s.uuid == BleConfig.serviceUuid).toList();
    if (matches.isEmpty) throw 'Service not found';
    final service = matches.first;

    for (final h in handlers) {
      final found =
          service.characteristics.where((c) => c.uuid == h.uuid).toList();
      if (found.isEmpty) {
        debugPrint('Characteristic ${h.uuid} missing, skipped');
        continue;
      }
      final c = found.first;

      // Listener is tied to this connection: removed automatically on
      // disconnect, so reconnecting never stacks duplicate listeners.
      d.cancelWhenDisconnected(c.onValueReceived.listen(h.onData));
      await c.setNotifyValue(true);

      // One initial read so the UI shows the current value right away.
      if (c.properties.read) {
        try {
          h.onData(await c.read());
        } catch (e) {
          debugPrint('Initial read failed for ${h.uuid}: $e');
        }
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