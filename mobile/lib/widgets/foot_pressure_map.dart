import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';
import '../services/centre_of_load_service.dart';
import '../theme/app_theme.dart';

/// Renders the eight-zone foot silhouette with normalized load heatmap
/// and optional Centre-of-Load (CoL) trajectory overlay.
class FootPressureMap extends StatelessWidget {
  const FootPressureMap({
    super.key,
    this.frame,
    this.loads,
    this.colTrajectory,
    this.instantaneousCol,
    this.showTrajectory = false,
    this.showHeatmap = true,
  });

  /// Single instantaneous frame (e.g. during live recording).
  final SensorFrame? frame;

  /// Direct 8-zone normalized load indices (e.g. session averages).
  /// Takes precedence over [frame] when provided.
  final List<double>? loads;

  /// Ordered trajectory points for Centre-of-Load path display.
  final List<CentreOfLoadPoint>? colTrajectory;

  /// Optional instantaneous Centre-of-Load point.
  final CentreOfLoadPoint? instantaneousCol;

  /// Whether to overlay the Centre-of-Load trajectory line and points.
  final bool showTrajectory;

  /// Whether to render the 8-zone heatmap circles.
  final bool showHeatmap;

  @override
  Widget build(BuildContext context) {
    final values = loads ??
        frame?.loads ??
        List<double>.filled(SensorZone.values.length, 0);
    final semantic = context.semanticColors;
    final textColor = Theme.of(context).colorScheme.onSurface;

    return Semantics(
      label: showTrajectory
          ? 'Foot silhouette with Estimated Centre of Load trajectory overlay'
          : 'Eight-zone plantar visualization using normalized load indices',
      child: AspectRatio(
        aspectRatio: 0.67,
        child: CustomPaint(
          painter: _FootPressurePainter(
            values: values,
            colTrajectory: colTrajectory,
            instantaneousCol: instantaneousCol,
            showTrajectory: showTrajectory,
            showHeatmap: showHeatmap,
            silhouetteFill: semantic.footSilhouetteFill,
            silhouetteStroke: semantic.footSilhouetteStroke,
            labelTextColor: textColor,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _FootPressurePainter extends CustomPainter {
  _FootPressurePainter({
    required this.values,
    required this.colTrajectory,
    required this.instantaneousCol,
    required this.showTrajectory,
    required this.showHeatmap,
    required this.silhouetteFill,
    required this.silhouetteStroke,
    required this.labelTextColor,
  });

  final List<double> values;
  final List<CentreOfLoadPoint>? colTrajectory;
  final CentreOfLoadPoint? instantaneousCol;
  final bool showTrajectory;
  final bool showHeatmap;
  final Color silhouetteFill;
  final Color silhouetteStroke;
  final Color labelTextColor;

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

    // 1. Foot silhouette base
    canvas.drawPath(foot, Paint()..color = silhouetteFill);
    canvas.drawPath(
      foot,
      Paint()
        ..color = silhouetteStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 2. Eight sensor zones heatmap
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

    if (showHeatmap) {
      // If overlaying trajectory, soften the heatmap fill slightly so the path pops.
      final alphaMultiplier = showTrajectory ? 0.45 : 0.86;

      for (var index = 0; index < zones.length; index++) {
        final placement = zones[index];
        final rawVal = index < values.length ? values[index] : 0.0;
        final value = rawVal.clamp(0.0, 100.0) / 100;
        final rect = Rect.fromCenter(
          center: Offset(width * placement.x, height * placement.y),
          width: width * placement.width,
          height: height * placement.height,
        );
        final fill = _loadColor(value);
        canvas.drawOval(
          rect,
          Paint()..color = fill.withValues(alpha: alphaMultiplier),
        );
        canvas.drawOval(
          rect,
          Paint()
            ..color = fill.withValues(alpha: showTrajectory ? 0.6 : 1.0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );

        final painter = TextPainter(
          text: TextSpan(
            text: SensorZone.values[index].shortLabel,
            style: TextStyle(
              color: value > 0.55 ? Colors.white : labelTextColor,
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

    // 3. Centre-of-Load Trajectory Overlay
    if (showTrajectory &&
        colTrajectory != null &&
        colTrajectory!.isNotEmpty) {
      canvas.save();
      // Clip to foot silhouette to guarantee no bleed outside the anatomy.
      canvas.clipPath(foot);

      final points = colTrajectory!;

      // Draw connecting trajectory line
      if (points.length >= 2) {
        final path = Path();
        path.moveTo(width * points.first.x, height * points.first.y);
        for (var i = 1; i < points.length; i++) {
          path.lineTo(width * points[i].x, height * points[i].y);
        }

        // Drop-shadow / halo line for high visibility on any background
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

        // Core trajectory line
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFF0D9488) // Deep Medical Teal
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }

      // Draw intermediate points
      for (var i = 1; i < points.length - 1; i++) {
        final pt = points[i];
        final center = Offset(width * pt.x, height * pt.y);
        canvas.drawCircle(
          center,
          3.2,
          Paint()..color = const Color(0xFF0D9488),
        );
        canvas.drawCircle(
          center,
          3.2,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }

      // Start point (Initial stance / Heel contact): Vibrant Green
      final start = points.first;
      final startCenter = Offset(width * start.x, height * start.y);
      canvas.drawCircle(
        startCenter,
        7.0,
        Paint()..color = const Color(0xFF16A34A).withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        startCenter,
        5.0,
        Paint()..color = const Color(0xFF16A34A),
      );
      canvas.drawCircle(
        startCenter,
        2.0,
        Paint()..color = Colors.white,
      );

      // End point (Terminal stance / Toe-off): Distinct Coral / Orange
      if (points.length > 1) {
        final end = points.last;
        final endCenter = Offset(width * end.x, height * end.y);
        canvas.drawCircle(
          endCenter,
          7.0,
          Paint()..color = const Color(0xFFEA580C).withValues(alpha: 0.35),
        );
        canvas.drawCircle(
          endCenter,
          5.0,
          Paint()..color = const Color(0xFFEA580C),
        );
        canvas.drawCircle(
          endCenter,
          2.0,
          Paint()..color = Colors.white,
        );
      }

      canvas.restore();
    }

    // 4. Instantaneous Centre-of-Load Point (if provided)
    if (instantaneousCol != null) {
      canvas.save();
      canvas.clipPath(foot);
      final instCenter =
          Offset(width * instantaneousCol!.x, height * instantaneousCol!.y);
      canvas.drawCircle(
        instCenter,
        9.0,
        Paint()..color = const Color(0xFF2563EB).withValues(alpha: 0.35),
      );
      canvas.drawCircle(
        instCenter,
        6.0,
        Paint()..color = const Color(0xFF2563EB),
      );
      canvas.drawCircle(
        instCenter,
        2.5,
        Paint()..color = Colors.white,
      );
      canvas.restore();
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
      !listEquals(values, oldDelegate.values) ||
      !listEquals(colTrajectory, oldDelegate.colTrajectory) ||
      instantaneousCol != oldDelegate.instantaneousCol ||
      showTrajectory != oldDelegate.showTrajectory ||
      showHeatmap != oldDelegate.showHeatmap ||
      silhouetteFill != oldDelegate.silhouetteFill ||
      silhouetteStroke != oldDelegate.silhouetteStroke ||
      labelTextColor != oldDelegate.labelTextColor;
}

class _ZonePlacement {
  const _ZonePlacement(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;
}
