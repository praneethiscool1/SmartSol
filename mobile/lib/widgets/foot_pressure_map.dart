import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';
import '../services/centre_of_load_service.dart';
import '../theme/app_theme.dart';
import '../utils/pressure_units.dart';

/// Renders the eight-zone foot map: an anatomical sole outline (with toes), a
/// smooth blended pressure heat-map clipped to the foot, a kPa value in each
/// zone, and an optional Centre-of-Load (CoL) trajectory overlay.
///
/// The foot is drawn as seen from underneath a **left** foot: the big toe and
/// the medial (inner) side are on the right, the little toe and the lateral
/// (outer) side are on the left, the heel is at the bottom.
///
/// Input values are the internal 0–100 load index; they are shown in kPa via
/// `pressure_units.dart`.
class FootPressureMap extends StatelessWidget {
  const FootPressureMap({
    super.key,
    this.frame,
    this.loads,
    this.colTrajectory,
    this.instantaneousCol,
    this.showTrajectory = false,
    this.showHeatmap = true,
    this.showValues = true,
  });

  /// Single instantaneous frame (e.g. during live recording).
  final SensorFrame? frame;

  /// Direct 8-zone load indices (e.g. session averages).
  /// Takes precedence over [frame] when provided.
  final List<double>? loads;

  /// Ordered trajectory points for Centre-of-Load path display.
  final List<CentreOfLoadPoint>? colTrajectory;

  /// Optional instantaneous Centre-of-Load point.
  final CentreOfLoadPoint? instantaneousCol;

  /// Whether to overlay the Centre-of-Load trajectory line and points.
  final bool showTrajectory;

  /// Whether to render the heat-map.
  final bool showHeatmap;

  /// Whether to print the kPa value inside each zone.
  final bool showValues;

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
          : 'Eight-zone plantar pressure map in kilopascals',
      child: AspectRatio(
        aspectRatio: 0.67,
        child: CustomPaint(
          painter: _FootPressurePainter(
            values: values,
            colTrajectory: colTrajectory,
            instantaneousCol: instantaneousCol,
            showTrajectory: showTrajectory,
            showHeatmap: showHeatmap,
            showValues: showValues,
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
    required this.showValues,
    required this.silhouetteFill,
    required this.silhouetteStroke,
    required this.labelTextColor,
  });

  final List<double> values;
  final List<CentreOfLoadPoint>? colTrajectory;
  final CentreOfLoadPoint? instantaneousCol;
  final bool showTrajectory;
  final bool showHeatmap;
  final bool showValues;
  final Color silhouetteFill;
  final Color silhouetteStroke;
  final Color labelTextColor;

  /// Toes as (centre x, centre y, radius x, radius y) in unit coordinates.
  /// Big toe on the right (medial), little toe on the left (lateral).
  static const List<List<double>> _toes = <List<double>>[
    <double>[0.655, 0.105, 0.092, 0.080], // hallux
    <double>[0.525, 0.118, 0.056, 0.052], // 2nd
    <double>[0.430, 0.143, 0.052, 0.048], // 3rd
    <double>[0.348, 0.172, 0.048, 0.045], // 4th
    <double>[0.275, 0.215, 0.044, 0.041], // 5th
  ];

  /// Builds the sole + toes outline as one merged path.
  static Path _footPath(double w, double h) {
    final sole = Path()
      ..moveTo(w * 0.24, h * 0.25)
      ..cubicTo(w * 0.30, h * 0.20, w * 0.52, h * 0.19, w * 0.71, h * 0.205)
      ..cubicTo(w * 0.81, h * 0.23, w * 0.81, h * 0.34, w * 0.77, h * 0.44)
      ..cubicTo(w * 0.73, h * 0.54, w * 0.66, h * 0.60, w * 0.67, h * 0.70)
      ..cubicTo(w * 0.69, h * 0.82, w * 0.71, h * 0.95, w * 0.50, h * 0.975)
      ..cubicTo(w * 0.29, h * 0.985, w * 0.27, h * 0.84, w * 0.30, h * 0.72)
      ..cubicTo(w * 0.32, h * 0.62, w * 0.28, h * 0.55, w * 0.24, h * 0.46)
      ..cubicTo(w * 0.20, h * 0.38, w * 0.20, h * 0.30, w * 0.24, h * 0.25)
      ..close();

    var foot = sole;
    for (final toe in _toes) {
      final oval = Path()
        ..addOval(
          Rect.fromCenter(
            center: Offset(w * toe[0], h * toe[1]),
            width: w * toe[2] * 2,
            height: h * toe[3] * 2,
          ),
        );
      foot = Path.combine(PathOperation.union, foot, oval);
    }
    return foot;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final foot = _footPath(width, height);

    // 1. Foot silhouette base
    canvas.drawPath(foot, Paint()..color = silhouetteFill);

    // 2. Smooth pressure heat-map, clipped to the foot.
    if (showHeatmap) {
      canvas.save();
      canvas.clipPath(foot);
      // Softer fill while a trajectory is drawn on top so the path stays clear.
      final strength = showTrajectory ? 0.55 : 1.0;

      for (var index = 0; index < _kZones.length; index++) {
        final placement = _kZones[index];
        final raw = index < values.length ? values[index] : 0.0;
        final safe = raw.isFinite ? raw : 0.0;
        final value = safe.clamp(0.0, 100.0).toDouble() / 100;
        if (value <= 0.005) continue;

        final centre = Offset(width * placement.x, height * placement.y);
        final radius = math.max(width * placement.width, height * placement.height) *
            (0.78 + 0.35 * value);
        final colour = _loadColor(value);
        final alpha =
            ((0.30 + 0.62 * math.sqrt(value)) * strength).clamp(0.0, 1.0).toDouble();
        final rect = Rect.fromCircle(center: centre, radius: radius);
        canvas.drawCircle(
          centre,
          radius,
          Paint()
            ..shader = RadialGradient(
              colors: <Color>[
                colour.withValues(alpha: alpha),
                colour.withValues(alpha: alpha * 0.55),
                colour.withValues(alpha: 0.0),
              ],
              stops: const <double>[0.0, 0.55, 1.0],
            ).createShader(rect),
        );
      }
      canvas.restore();
    }

    // 3. Outline on top of the heat-map.
    canvas.drawPath(
      foot,
      Paint()
        ..color = silhouetteStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );

    // 4. kPa value in each zone.
    if (showHeatmap && showValues) {
      for (var index = 0; index < _kZones.length; index++) {
        final placement = _kZones[index];
        final raw = index < values.length ? values[index] : 0.0;
        final safe = raw.isFinite ? raw : 0.0;
        final clamped = safe.clamp(0.0, 100.0).toDouble();
        final value = clamped / 100;
        final text = indexToKpa(clamped) < 2
            ? '–'
            : formatPressureValue(clamped);
        final onWarm = value > 0.62;
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: onWarm ? Colors.white : labelTextColor,
              fontSize: width * 0.040,
              fontWeight: FontWeight.w800,
              shadows: onWarm
                  ? const <Shadow>[
                      Shadow(color: Color(0x66000000), blurRadius: 2),
                    ]
                  : null,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: width * 0.22);
        painter.paint(
          canvas,
          Offset(
            width * placement.x - painter.width / 2,
            height * placement.y - painter.height / 2,
          ),
        );
      }
    }

    // 5. Centre-of-Load Trajectory Overlay
    if (showTrajectory &&
        colTrajectory != null &&
        colTrajectory!.isNotEmpty) {
      canvas.save();
      canvas.clipPath(foot);

      final points = colTrajectory!;

      if (points.length >= 2) {
        final path = Path();
        path.moveTo(width * points.first.x, height * points.first.y);
        for (var i = 1; i < points.length; i++) {
          path.lineTo(width * points[i].x, height * points[i].y);
        }

        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFF0D9488)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }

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

      // Start point (heel contact): green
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
      canvas.drawCircle(startCenter, 2.0, Paint()..color = Colors.white);

      // End point (toe-off): orange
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
        canvas.drawCircle(endCenter, 2.0, Paint()..color = Colors.white);
      }

      canvas.restore();
    }

    // 6. Instantaneous Centre-of-Load point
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
      canvas.drawCircle(instCenter, 2.5, Paint()..color = Colors.white);
      canvas.restore();
    }
  }

  /// Shared colour ramp (also used by the legend): blue -> teal -> yellow ->
  /// orange -> red as pressure rises.
  Color _loadColor(double value) => pressureColor(value);

  /// Zone centres must stay identical to `CentreOfLoadService._zoneX/_zoneY`.
  /// Order = `SensorZone.values`.
  static const List<_ZonePlacement> _kZones = <_ZonePlacement>[
    _ZonePlacement(0.57, 0.82, 0.18, 0.12), // heel medial
    _ZonePlacement(0.43, 0.82, 0.18, 0.12), // heel lateral
    _ZonePlacement(0.36, 0.58, 0.16, 0.13), // lateral midfoot
    _ZonePlacement(0.57, 0.40, 0.15, 0.10), // MTH1
    _ZonePlacement(0.47, 0.32, 0.18, 0.11), // MTH2-3
    _ZonePlacement(0.31, 0.39, 0.15, 0.10), // MTH5
    _ZonePlacement(0.64, 0.13, 0.13, 0.15), // big toe
    _ZonePlacement(0.39, 0.15, 0.20, 0.10), // toes 2-4
  ];

  @override
  bool shouldRepaint(covariant _FootPressurePainter oldDelegate) =>
      !listEquals(values, oldDelegate.values) ||
      !listEquals(colTrajectory, oldDelegate.colTrajectory) ||
      instantaneousCol != oldDelegate.instantaneousCol ||
      showTrajectory != oldDelegate.showTrajectory ||
      showHeatmap != oldDelegate.showHeatmap ||
      showValues != oldDelegate.showValues ||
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

/// Colour for a normalised pressure (0 = none, 1 = full scale).
/// Used by the foot map, the legend and the zone bars so they always agree.
Color pressureColor(double value) {
  final v = value.isFinite ? value.clamp(0.0, 1.0).toDouble() : 0.0;
  const stops = <double>[0.0, 0.25, 0.50, 0.75, 1.0];
  const colours = <Color>[
    Color(0xFF2A7DE1), // blue    ~0 kPa
    Color(0xFF18B49C), // teal    ~100 kPa
    Color(0xFFF4D35E), // yellow  ~200 kPa
    Color(0xFFF08A3C), // orange  ~300 kPa
    Color(0xFFE5453A), // red     ~400 kPa
  ];
  for (var i = 0; i < stops.length - 1; i++) {
    if (v <= stops[i + 1]) {
      final t = (v - stops[i]) / (stops[i + 1] - stops[i]);
      return Color.lerp(colours[i], colours[i + 1], t)!;
    }
  }
  return colours.last;
}
