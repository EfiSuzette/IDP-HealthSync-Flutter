import 'dart:async';
import 'dart:math';
import '../ble/voice_packet_parser.dart';
import '../models/sensor_data.dart';
import 'sensor_repository.dart';

class MockSensorRepository implements SensorRepository {
  final _data = StreamController<SensorData>.broadcast();
  final _steps = StreamController<int>.broadcast();
  final _sos = StreamController<bool>.broadcast();
  final _voice = StreamController<VoiceMessage>.broadcast();
  final _status = StreamController<WatchStatus>.broadcast();
  Timer? _timer;
  Timer? _stepTimer;
  final List<Timer> _oneShots = [];
  int _t = 0;
  int _stepCount = 0;

  @override
  Stream<SensorData> get sensorStream => _data.stream;
  @override
  Stream<int> get stepStream => _steps.stream;
  @override
  Stream<bool> get sosStream => _sos.stream;
  @override
  Stream<VoiceMessage> get voiceStream => _voice.stream;
  @override
  Stream<WatchStatus> get status => _status.stream;

  @override
  Future<void> connect() async {
    _status.add(WatchStatus.connecting);
    await Future.delayed(const Duration(seconds: 1));
    _status.add(WatchStatus.connected);

    _sos.add(false); // initial state, like the read on connect

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _t++;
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

    for (final t in _oneShots) {
      t.cancel();
    }
    _oneShots
      ..clear()
      ..addAll([
        Timer(const Duration(seconds: 20), () => _sos.add(true)),
        Timer(const Duration(seconds: 30), () => _sos.add(false)),
        Timer(const Duration(seconds: 5), () => _voice.add(const VoiceMessage('Headache'))),
        Timer(const Duration(seconds: 7), () => _voice.add(const VoiceMessage('Nausea'))),
        Timer(const Duration(seconds: 9), () => _voice.add(const VoiceMessage('Done'))),
      ]);
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    _stepTimer?.cancel();
    for (final t in _oneShots) {
      t.cancel();
    }
    _status.add(WatchStatus.disconnected);
  }
}