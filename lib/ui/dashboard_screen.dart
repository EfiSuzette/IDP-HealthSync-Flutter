import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/sensor_repository.dart';
import '../models/sensor_data.dart';
import 'waveform_chart.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final SensorRepository repo;
  StreamSubscription<SensorData>? _sub;
  StreamSubscription<int>? _stepSub;
  SensorData? latest;
  int? steps;
  final List<double> irBuffer = [];
  static const maxPoints = 150;
  static const stepGoal = 10000;

  @override
  void initState() {
    super.initState();
    repo = context.read<SensorRepository>();
    _sub = repo.sensorStream.listen((d) {
      setState(() {
        latest = d;
        irBuffer.add(d.ir.toDouble());
        if (irBuffer.length > maxPoints) irBuffer.removeAt(0);
      });
    });
    _stepSub = repo.stepStream.listen((s) => setState(() => steps = s));
  }

  @override
  void dispose() {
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
        d == null ? 0.0 : sqrt(d.ax * d.ax + d.ay * d.ay + d.az * d.az) / 1000;

    return Scaffold(
      appBar: AppBar(title: const Text('Smartwatch Monitor')),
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
                              onPressed: repo.disconnect,
                              child: const Text('Disconnect'))
                          : FilledButton(
                              onPressed: repo.connect,
                              child: const Text('Connect')),
                    ],
                  ),
                ),
              );
            },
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

          // Waveform card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Live IR signal (MAX30102)',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 140,
                    child: WaveformChart(
                        samples: irBuffer,
                        color: Theme.of(context).colorScheme.primary),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Metric grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.6,
            children: [
              _metric(Icons.thermostat, 'Temperature',
                  d == null ? '--' : d.temperature.toStringAsFixed(2), '°C'),
              _metric(Icons.directions_run, 'Motion',
                  d == null ? '--' : motion.toStringAsFixed(2), 'g'),
              _metric(Icons.light_mode, 'IR (raw)',
                  d == null ? '--' : '${d.ir}', ''),
              _metric(Icons.light_mode_outlined, 'RED (raw)',
                  d == null ? '--' : '${d.red}', ''),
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
                  _axisRow('Accel (mg)', d?.ax, d?.ay, d?.az, 0),
                  _axisRow('Gyro (°/s)', d?.gx, d?.gy, d?.gz, 2),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Pending vitals
          const Card(
            child: ListTile(
              leading: Icon(Icons.favorite_border),
              title: Text('Heart rate / SpO₂'),
              subtitle: Text(
                  'Calculated from IR/RED on the phone (in development)'),
              trailing: Text('Pending'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(IconData icon, String label, String value, String unit) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(label),
            ]),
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