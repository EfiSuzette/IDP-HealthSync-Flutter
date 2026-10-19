import 'dart:math';
import 'package:flutter/material.dart';

class WaveformChart extends StatelessWidget {
  final List<double> samples;
  final Color color;
  const WaveformChart({super.key, required this.samples, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WavePainter(samples, color),
      size: Size.infinite,
    );
  }
}

class _WavePainter extends CustomPainter {
  final List<double> s;
  final Color color;
  _WavePainter(this.s, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (s.length < 2) return;
    final minV = s.reduce(min);
    final maxV = s.reduce(max);
    final range = (maxV - minV) == 0 ? 1.0 : (maxV - minV);

    final path = Path();
    for (var i = 0; i < s.length; i++) {
      final x = i / (s.length - 1) * size.width;
      final y = size.height - ((s[i] - minV) / range) * size.height;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}