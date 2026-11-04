import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';

class FootPressureMap extends StatelessWidget {
  const FootPressureMap({super.key, required this.frame});

  final SensorFrame? frame;

  @override
  Widget build(BuildContext context) {
    final values =
        frame?.loads ?? List<double>.filled(SensorZone.values.length, 0);
    return Semantics(
      label: 'Eight-zone plantar visualization using normalized load indices',
      child: AspectRatio(
        aspectRatio: 0.67,
        child: CustomPaint(
          painter: _FootPressurePainter(values),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _FootPressurePainter extends CustomPainter {
  _FootPressurePainter(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final foot = Path()
      ..moveTo(width * 0.50, height * 0.025)
      ..cubicTo(
        width * 0.66,
        height * 0.03,
        width * 0.79,
        height * 0.15,
        width * 0.76,
        height * 0.32,
      )
      ..cubicTo(
        width * 0.73,
        height * 0.47,
        width * 0.70,
        height * 0.57,
        width * 0.80,
        height * 0.70,
      )
      ..cubicTo(
        width * 0.92,
        height * 0.86,
        width * 0.75,
        height * 0.98,
        width * 0.51,
        height * 0.98,
      )
      ..cubicTo(
        width * 0.23,
        height * 0.99,
        width * 0.09,
        height * 0.86,
        width * 0.20,
        height * 0.68,
      )
      ..cubicTo(
        width * 0.30,
        height * 0.52,
        width * 0.24,
        height * 0.40,
        width * 0.25,
        height * 0.29,
      )
      ..cubicTo(
        width * 0.27,
        height * 0.12,
        width * 0.35,
        height * 0.03,
        width * 0.50,
        height * 0.025,
      )
      ..close();

    canvas.drawPath(foot, Paint()..color = const Color(0xFFEAF2F7));
    canvas.drawPath(
      foot,
      Paint()
        ..color = const Color(0xFF7D95A5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    final zones = <_ZonePlacement>[
      const _ZonePlacement(0.43, 0.82, 0.18, 0.12),
      const _ZonePlacement(0.58, 0.82, 0.18, 0.12),
      const _ZonePlacement(0.36, 0.58, 0.16, 0.13),
      const _ZonePlacement(0.57, 0.40, 0.15, 0.10),
      const _ZonePlacement(0.47, 0.32, 0.18, 0.11),
      const _ZonePlacement(0.31, 0.39, 0.15, 0.10),
      const _ZonePlacement(0.64, 0.13, 0.13, 0.15),
      const _ZonePlacement(0.39, 0.15, 0.20, 0.10),
    ];

    for (var index = 0; index < zones.length; index++) {
      final placement = zones[index];
      final value = values[index].clamp(0, 100) / 100;
      final rect = Rect.fromCenter(
        center: Offset(width * placement.x, height * placement.y),
        width: width * placement.width,
        height: height * placement.height,
      );
      final fill = _loadColor(value);
      canvas.drawOval(rect, Paint()..color = fill.withValues(alpha: 0.86));
      canvas.drawOval(
        rect,
        Paint()
          ..color = fill
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      final painter = TextPainter(
        text: TextSpan(
          text: SensorZone.values[index].shortLabel,
          style: TextStyle(
            color: value > 0.55 ? Colors.white : const Color(0xFF17344A),
            fontSize: width * 0.032,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: rect.width - 4);
      painter.paint(
        canvas,
        Offset(
          rect.center.dx - painter.width / 2,
          rect.center.dy - painter.height / 2,
        ),
      );
    }
  }

  Color _loadColor(double value) {
    if (value < 0.33) {
      return Color.lerp(
        const Color(0xFF2A7DE1),
        const Color(0xFF18B49C),
        value / 0.33,
      )!;
    }
    if (value < 0.66) {
      return Color.lerp(
        const Color(0xFF18B49C),
        const Color(0xFFF4D35E),
        (value - 0.33) / 0.33,
      )!;
    }
    return Color.lerp(
      const Color(0xFFF4D35E),
      const Color(0xFFE95D4F),
      (value - 0.66) / 0.34,
    )!;
  }

  @override
  bool shouldRepaint(covariant _FootPressurePainter oldDelegate) =>
      !listEquals(values, oldDelegate.values);
}

class _ZonePlacement {
  const _ZonePlacement(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;
}
