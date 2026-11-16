import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';
import '../models/gait_analysis.dart';
import '../services/cycle_profile_service.dart';

class CycleOverlayCard extends StatefulWidget {
  const CycleOverlayCard({
    super.key,
    required this.frames,
    required this.cycles,
  });
  final List<SensorFrame> frames;
  final List<DetectedGaitCycle> cycles;
  @override
  State<CycleOverlayCard> createState() => _CycleOverlayCardState();
}

class _CycleOverlayCardState extends State<CycleOverlayCard> {
  int _zone = -1;
  late CycleProfileResult _result;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void didUpdateWidget(CycleOverlayCard old) {
    super.didUpdateWidget(old);
    if (old.frames != widget.frames || old.cycles != widget.cycles) {
      _calculate();
    }
  }

  void _calculate() => _result = const CycleProfileService().build(
    widget.frames,
    widget.cycles,
    zone: _zone < 0 ? null : _zone,
  );
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your cycles, aligned',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Each curve spans 0–100% of detected contact. Alignment uses recorded time, not sample position.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _zone,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Load signal'),
            items: [
              const DropdownMenuItem(
                value: -1,
                child: Text('Mean of eight zones'),
              ),
              for (final zone in SensorZone.values)
                DropdownMenuItem(value: zone.index, child: Text(zone.label)),
            ],
            onChanged: (v) => setState(() {
              _zone = v!;
              _calculate();
            }),
          ),
          const SizedBox(height: 16),
          if (_result.profiles.isEmpty)
            const Text('No complete cycles are available for an overlay.')
          else ...[
            Semantics(
              label:
                  'Normalized load from zero to one hundred over detected contact; ${_result.profiles.length} usable cycles',
              child: SizedBox(
                height: 190,
                width: double.infinity,
                child: CustomPaint(
                  painter: _OverlayPainter(
                    _result,
                    Theme.of(context).colorScheme,
                    Theme.of(context).textTheme.bodySmall!,
                  ),
                ),
              ),
            ),
            const Text(
              '0%                 Detected contact                 100%',
            ),
            const SizedBox(height: 8),
            Text(
              '${_result.profiles.length} usable · ${_result.rejected.length} excluded. Thin lines: individual cycles (up to 60 shown).',
            ),
            Text(
              _result.mean == null
                  ? 'At least three usable cycles are needed for an average and spread.'
                  : 'Bold line: mean of all usable cycles. Shading: ±1 standard deviation; descriptive spread, not a confidence interval or health range.',
            ),
          ],
          if (_result.rejected.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Why cycles were excluded'),
              children: [
                for (final entry in _result.rejected.entries.take(30))
                  ListTile(
                    dense: true,
                    title: Text('Cycle ${entry.key + 1}'),
                    subtitle: Text(entry.value),
                  ),
                if (_result.rejected.length > 30)
                  const Text('Showing the first 30 exclusions.'),
              ],
            ),
        ],
      ),
    ),
  );
}

class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.result, this.colors, this.labelStyle);
  final CycleProfileResult result;
  final ColorScheme colors;
  final TextStyle labelStyle;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      28,
      8,
      math.max(1, size.width - 36),
      size.height - 20,
    );
    Offset point(int i, double value, int n) => Offset(
      rect.left + rect.width * i / (n - 1),
      rect.bottom - value.clamp(0, 100) / 100 * rect.height,
    );
    for (final value in [0, 25, 50, 75, 100]) {
      final y = rect.bottom - value / 100 * rect.height;
      canvas.drawLine(
        Offset(rect.left, y),
        Offset(rect.right, y),
        Paint()..color = colors.outlineVariant,
      );
      final label = TextPainter(
        text: TextSpan(
          text: '$value',
          style: labelStyle.copyWith(
            fontSize: 10,
            color: colors.onSurfaceVariant,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(0, y - label.height / 2));
    }
    void line(List<double> values, Paint paint) {
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final p = point(i, values[i], values.length);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(path, paint..style = PaintingStyle.stroke);
    }

    final mean = result.mean;
    final sd = result.deviation;
    if (mean != null && sd != null) {
      final band = Path();
      for (var i = 0; i < mean.length; i++) {
        final p = point(i, mean[i] + sd[i], mean.length);
        if (i == 0) {
          band.moveTo(p.dx, p.dy);
        } else {
          band.lineTo(p.dx, p.dy);
        }
      }
      for (var i = mean.length - 1; i >= 0; i--) {
        final p = point(i, mean[i] - sd[i], mean.length);
        band.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        band..close(),
        Paint()..color = colors.primary.withValues(alpha: 0.18),
      );
    }
    for (final profile in result.profiles.take(60)) {
      line(
        profile.values,
        Paint()
          ..color = colors.primary.withValues(alpha: 0.22)
          ..strokeWidth = 1,
      );
    }
    if (mean != null) {
      line(
        mean,
        Paint()
          ..color = colors.primary
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(_OverlayPainter old) =>
      old.result != result ||
      old.colors != colors ||
      old.labelStyle != labelStyle;
}
