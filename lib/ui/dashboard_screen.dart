import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/sensor_repository.dart';
import '../models/sensor_data.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<SensorRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Smartwatch')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<WatchStatus>(
            stream: repo.status,
            initialData: WatchStatus.disconnected,
            builder: (context, snap) => Text(
              'Status: ${snap.data!.name}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton(
                  onPressed: repo.connect, child: const Text('Connect')),
              const SizedBox(width: 12),
              OutlinedButton(
                  onPressed: repo.disconnect, child: const Text('Disconnect')),
            ],
          ),
          const SizedBox(height: 24),
          StreamBuilder<SensorData>(
            stream: repo.sensorStream,
            builder: (context, snap) {
              final d = snap.data;
              if (d == null) return const Text('No data yet');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row('IR (raw)', '${d.ir}'),
                  _row('RED (raw)', '${d.red}'),
                  _row('Temperature', '${d.temperature.toStringAsFixed(2)} °C'),
                  _row('Accel X / Y / Z (mg)',
                      '${d.ax.toStringAsFixed(0)} / ${d.ay.toStringAsFixed(0)} / ${d.az.toStringAsFixed(0)}'),
                  _row('Gyro X / Y / Z (°/s)',
                      '${d.gx.toStringAsFixed(2)} / ${d.gy.toStringAsFixed(2)} / ${d.gz.toStringAsFixed(2)}'),
                  _row('Heart rate', 'pending'),
                  _row('SpO₂', 'pending'),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(value)],
        ),
      );
}