import 'dart:async';
import 'dart:math';
import '../models/sensor_data.dart';
import 'sensor_repository.dart';

class MockSensorRepository implements SensorRepository {
  final _data = StreamController<SensorData>.broadcast();
  final _steps = StreamController<int>.broadcast();
  final _status = StreamController<WatchStatus>.broadcast();
  Timer? _timer;
  Timer? _stepTimer;
  int _t = 0;
  int _stepCount = 0;

  @override
  Stream<SensorData> get sensorStream => _data.stream;

  @override
  Stream<int> get stepStream => _steps.stream;

  @override
  Stream<WatchStatus> get status => _status.stream;

  @override
  Future<void> connect() async {
    _status.add(WatchStatus.connecting);
    await Future.delayed(const Duration(seconds: 1));
    _status.add(WatchStatus.connected);

    // Matches the watch: one packet roughly every 200 ms
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _t++;
      // Every 40 packets (~8 s), simulate 3 s of "no valid reading"
      final invalid = (_t % 40) >= 25;
      _data.add(SensorData(
        heartRate: invalid ? null : (72 + 6 * sin(_t / 10)).round(),
        spo2: invalid ? null : (97 + sin(_t / 15)).round(),
        temperature: 36.6 + 0.1 * sin(_t / 50),
        ax: 0.01 * sin(_t / 10),
        ay: -0.005,
        az: 1.0,
        gx: sin(_t / 7),
        gy: 0,
        gz: 0,
      ));
    });

    _stepCount = 0;
    _stepTimer?.cancel();
    _stepTimer = Timer.periodic(const Duration(milliseconds: 600), (_) {
      _stepCount += 1;
      _steps.add(_stepCount);
    });
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    _stepTimer?.cancel();
    _status.add(WatchStatus.disconnected);
  }
}