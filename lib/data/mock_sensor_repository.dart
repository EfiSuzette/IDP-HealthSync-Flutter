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

    // Sensor stream at 25 Hz
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      _t++;
      final pulse = sin(_t * 2 * pi * 1.2 / 25); // ~72 bpm
      _data.add(SensorData(
        ir: (100000 + 3000 * pulse).round(),
        red: (50000 + 1500 * pulse).round(),
        temperature: 36.6 + 0.1 * sin(_t / 50),
        ax: 10 * sin(_t / 10),
        ay: -5,
        az: 1000,
        gx: sin(_t / 7),
        gy: 0,
        gz: 0,
      ));
    });

    // Step stream: one step every 0.6 s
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