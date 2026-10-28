class SensorData {
  final int? heartRate; // bpm, null when HR flag is clear
  final int? spo2; // %, null when SpO2 flag is clear
  final double temperature; // °C
  final double ax, ay, az; // g
  final double gx, gy, gz; // scale /100 (unit to be confirmed by Watch Team)
  final DateTime receivedAt;

  SensorData({
    required this.heartRate,
    required this.spo2,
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