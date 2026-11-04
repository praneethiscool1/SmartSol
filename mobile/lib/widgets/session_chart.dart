import 'package:flutter/material.dart';

import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';

class SessionChart extends StatelessWidget {
  const SessionChart({super.key, required this.frames, required this.zone});

  final List<SensorFrame> frames;
  final SensorZone zone;

  @override
  Widget build(BuildContext context) {
    if (frames.length < 2) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('Not enough recorded frames for a chart.')),
      );
    }
    return SizedBox(
      height: 180,
      child: CustomPaint(
        painter: _SessionChartPainter(
          frames: frames,
          zone: zone,
          lineColor: Theme.of(context).colorScheme.primary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SessionChartPainter extends CustomPainter {
  const _SessionChartPainter({
    required this.frames,
    required this.zone,
    required this.lineColor,
  });

  final List<SensorFrame> frames;
  final SensorZone zone;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0;
    const top = 12.0;
    const right = 12.0;
    const bottom = 24.0;
    final chart = Rect.fromLTWH(
      left,
      top,
      size.width - left - right,
      size.height - top - bottom,
    );
    final grid = Paint()
      ..color = const Color(0xFFCED9E0)
      ..strokeWidth = 1;
    for (var index = 0; index <= 4; index++) {
      final y = chart.bottom - chart.height * index / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), grid);
    }

    final line = Path();
    for (var index = 0; index < frames.length; index++) {
      final x = chart.left + chart.width * index / (frames.length - 1);
      final y =
          chart.bottom - chart.height * (frames[index].valueFor(zone) / 100);
      if (index == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );

    final labels = <String>['100', '75', '50', '25', '0'];
    for (var index = 0; index < labels.length; index++) {
      final text = TextPainter(
        text: TextSpan(
          text: labels[index],
          style: const TextStyle(color: Color(0xFF607887), fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final y = chart.top + chart.height * index / 4 - text.height / 2;
      text.paint(canvas, Offset(0, y));
    }
  }

  @override
  bool shouldRepaint(covariant _SessionChartPainter oldDelegate) =>
      oldDelegate.frames != frames ||
      oldDelegate.zone != zone ||
      oldDelegate.lineColor != lineColor;
}
