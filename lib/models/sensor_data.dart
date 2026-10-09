class SensorData {
  final int ir; // raw ADC, uint24
  final int red; // raw ADC, uint24
  final double temperature; // °C
  final double ax, ay, az; // mg
  final double gx, gy, gz; // °/s
  final DateTime receivedAt;

  SensorData({
    required this.ir,
    required this.red,
    required this.temperature,
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
    DateTime? receivedAt,
  }) : receivedAt = receivedAt ?? DateTime.now();
}

enum WatchStatus { disconnected, scanning, connecting, connected, reconnecting }