import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/sensor_repository.dart';
import '../models/sensor_data.dart';
import 'assistant_screen.dart';
import 'waveform_chart.dart';
import 'alerts_section.dart';
import '../services/background_service.dart';
import '../services/sos_alert_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final SosAlertService _sosAlert;
  late final SensorRepository repo;
  StreamSubscription<SensorData>? _sub;
  StreamSubscription<int>? _stepSub;
  SensorData? latest;
  int? steps;
  final List<double> hrBuffer = []; // only valid HR readings
  static const maxPoints = 100;
  static const stepGoal = 10000;

  @override
  void initState() {
    super.initState();
    repo = context.read<SensorRepository>();
    _sosAlert = SosAlertService(repo)..start();
    _sub = repo.sensorStream.listen((d) {
      setState(() {
        latest = d;
        if (d.heartRate != null) {
          hrBuffer.add(d.heartRate!.toDouble());
          if (hrBuffer.length > maxPoints) hrBuffer.removeAt(0);
        }
      });
    });
    _stepSub = repo.stepStream.listen((s) => setState(() => steps = s));
  }

  @override
  void dispose() {
    _sosAlert.dispose();
    _sub?.cancel();
    _stepSub?.cancel();
    super.dispose();
  }

  Color _statusColor(WatchStatus s) {
    switch (s) {
      case WatchStatus.connected:
        return Colors.green;
      case WatchStatus.disconnected:
        return Colors.grey;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = latest;
    final motion =
        d == null ? 0.0 : sqrt(d.ax * d.ax + d.ay * d.ay + d.az * d.az);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smartwatch Monitor'),
        actions: [
          IconButton(
            tooltip: 'Health assistant',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AssistantScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Connection card
          StreamBuilder<WatchStatus>(
            stream: repo.status,
            initialData: WatchStatus.disconnected,
            builder: (context, snap) {
              final s = snap.data!;
              final connected = s == WatchStatus.connected;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.circle, color: _statusColor(s), size: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.name[0].toUpperCase() + s.name.substring(1),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      connected
    ? OutlinedButton(
        onPressed: () async {
          await repo.disconnect();
          await BackgroundService.stop();
        },
        child: const Text('Disconnect'))
    : FilledButton(
        onPressed: () async {
          final ok = await BackgroundService.start();
          if (ok) await repo.connect();
        },
        child: const Text('Connect')),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
                    const AlertsSection(),

          // Vitals: HR + SpO2
          Row(
            children: [
              Expanded(
                child: _vitalCard(
                  Icons.favorite,
                  'Heart rate',
                  d?.heartRate?.toString() ?? '--',
                  'bpm',
                  Colors.redAccent,
                  d != null && d.heartRate == null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _vitalCard(
                  Icons.bloodtype,
                  'SpO₂',
                  d?.spo2?.toString() ?? '--',
                  '%',
                  Colors.blueAccent,
                  d != null && d.spo2 == null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Steps card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.directions_walk),
                    const SizedBox(width: 8),
                    Text('Steps',
                        style: Theme.of(context).textTheme.titleMedium),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    steps == null ? '--' : '$steps',
                    style: const TextStyle(
                        fontSize: 40, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: ((steps ?? 0) / stepGoal).clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 4),
                  Text('Goal: $stepGoal steps',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Heart-rate trend
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Heart rate trend',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 120,
                    child: hrBuffer.length < 2
                        ? const Center(child: Text('Waiting for valid readings'))
                        : WaveformChart(
                            samples: hrBuffer,
                            color: Colors.redAccent,
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Temperature + motion
          Row(
            children: [
              Expanded(
                child: _metric(Icons.thermostat, 'Temperature',
                    d == null ? '--' : d.temperature.toStringAsFixed(2), '°C'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _metric(Icons.directions_run, 'Motion',
                    d == null ? '--' : motion.toStringAsFixed(2), 'g'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // IMU card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Motion sensor (QMI8658)',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  _axisRow('Accel (g)', d?.ax, d?.ay, d?.az, 3),
                  _axisRow('Gyro', d?.gx, d?.gy, d?.gz, 2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _vitalCard(IconData icon, String label, String value, String unit,
      Color color, bool noSignal) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(label),
            ]),
            const SizedBox(height: 10),
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: value,
                  style: const TextStyle(
                      fontSize: 32, fontWeight: FontWeight.bold)),
              TextSpan(text: ' $unit'),
            ])),
            const SizedBox(height: 4),
            Text(
              noSignal ? 'No valid reading' : ' ',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String label, String value, String unit) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(label),
            ]),
            const SizedBox(height: 10),
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: value,
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.bold)),
              TextSpan(text: ' $unit'),
            ])),
          ],
        ),
      ),
    );
  }

  Widget _axisRow(String label, double? x, double? y, double? z, int dp) {
    String f(double? v) => v == null ? '--' : v.toStringAsFixed(dp);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text('X ${f(x)}   Y ${f(y)}   Z ${f(z)}'),
        ],
      ),
    );
  }
}
