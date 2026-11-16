import 'package:flutter/material.dart';

import '../models/personal_baseline.dart';
import '../models/walking_session.dart';
import '../services/personal_baseline_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pressure_units.dart';

enum TrendMetric {
  meanLoad('Mean Pressure', 'kPa'),
  cadence('Cadence', 'spm'),
  stanceDuration('Stance Time', 'ms');

  const TrendMetric(this.label, this.unit);
  final String label;
  final String unit;
}

/// Chronological longitudinal trend visualization with personal baseline reference bands.
class LongitudinalTrendChart extends StatefulWidget {
  const LongitudinalTrendChart({
    super.key,
    required this.history,
    this.initialMetric = TrendMetric.meanLoad,
  });

  final List<WalkingSession> history;
  final TrendMetric initialMetric;

  @override
  State<LongitudinalTrendChart> createState() => _LongitudinalTrendChartState();
}

class _LongitudinalTrendChartState extends State<LongitudinalTrendChart> {
  late TrendMetric _selectedMetric;
  int? _selectedSessionIndex;

  @override
  void initState() {
    super.initState();
    _selectedMetric = widget.initialMetric;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.semanticColors;

    // Filter by dominant modality (simulated vs real)
    final chronological = List<WalkingSession>.from(widget.history)
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    final isSimulated = chronological.isEmpty || chronological.last.isSimulated;
    final sessions = chronological
        .where(
          (s) =>
              s.isSimulated == isSimulated &&
              PersonalBaselineService.contextsMatch(s, chronological.last),
        )
        .toList(growable: false);

    const baselineService = PersonalBaselineService();
    final baseline = baselineService.build(sessions, isSimulated: isSimulated);
    final isEstablished = baseline.isEstablished;
    final validCount = baseline.sessionCount;
    final requiredCount = baseline.requiredSessionCount;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Header
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.trending_up,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Longitudinal trends',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        sessions.isEmpty
                            ? 'No sessions available'
                            : '${sessions.length} chronological ${isSimulated ? "simulated" : "recorded"} session${sessions.length == 1 ? "" : "s"}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Metric Selector
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<TrendMetric>(
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: WidgetStateProperty.all(
                    theme.textTheme.labelSmall?.copyWith(fontSize: 10.5),
                  ),
                ),
                segments: TrendMetric.values
                    .map((metric) {
                      return ButtonSegment<TrendMetric>(
                        value: metric,
                        label: Text(metric.label),
                      );
                    })
                    .toList(growable: false),
                selected: <TrendMetric>{_selectedMetric},
                onSelectionChanged: (selection) {
                  setState(() {
                    _selectedMetric = selection.first;
                    _selectedSessionIndex = null;
                  });
                },
              ),
            ),
            const SizedBox(height: 14),

            // Baseline Status Banner
            if (sessions.isNotEmpty)
              _buildBaselineStatusBanner(
                context,
                isEstablished,
                validCount,
                requiredCount,
                isSimulated,
              ),

            const SizedBox(height: 12),

            // Chart Content
            if (sessions.isEmpty)
              _buildEmptyState(
                context,
                'No recorded sessions',
                'Complete walking sessions to visualize historical metric trends.',
              )
            else if (sessions.length == 1)
              _buildSingleSessionNotice(context, sessions.first)
            else
              _buildChart(context, sessions, baseline, semantic),

            const SizedBox(height: 12),

            // Non-clinical disclaimer
            Text(
              'Simulated demo pressure in kPa (approximate, not calibrated). Mean pressure averages the whole recording, including time with the foot in the air. Trends reflect within-person variation and are not clinical assessments.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBaselineStatusBanner(
    BuildContext context,
    bool isEstablished,
    int validCount,
    int requiredCount,
    bool isSimulated,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (isEstablished) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colorScheme.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.verified_user_outlined,
              size: 16,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Personal baseline established from $validCount valid sessions. Shaded bands describe this displayed collection (including the plotted sessions), not a prediction from earlier recordings.',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.hourglass_top_outlined,
                size: 15,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Establishing personal baseline: $validCount of $requiredCount valid sessions',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              Text(
                '$validCount/$requiredCount',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (validCount / requiredCount).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: colorScheme.outlineVariant.withValues(
                alpha: 0.3,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Personal reference bands (mean ± SD) require at least 5 valid sessions. Trends are currently plotted without reference bands.',
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 10.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleSessionNotice(
    BuildContext context,
    WalkingSession session,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final val = _valueForSession(session, _selectedMetric);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.show_chart, size: 32, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(
            'Single session recorded',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${formatSessionDate(session.startedAt)} • ${_selectedMetric.label}: ${val != null ? "${val.toStringAsFixed(1)} ${_selectedMetric.unit}" : "Unavailable"}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'At least 2 sessions are needed to plot trend lines, and 5 valid sessions to establish reference bands.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, String title, String subtitle) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: <Widget>[
            Icon(
              Icons.timeline_outlined,
              size: 40,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChart(
    BuildContext context,
    List<WalkingSession> sessions,
    PersonalBaseline baseline,
    AppSemanticColors semantic,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Extract values
    final values = sessions
        .map((s) => _valueForSession(s, _selectedMetric))
        .toList(growable: false);

    // Extract baseline statistics if established
    BaselineMetric? baselineMetric;
    if (baseline.isEstablished) {
      final metricKey = switch (_selectedMetric) {
        TrendMetric.meanLoad => 'Mean load index',
        TrendMetric.cadence => 'Cadence estimate',
        TrendMetric.stanceDuration => null,
      };
      if (metricKey != null) {
        baselineMetric = baseline.metrics[metricKey];
        if ((baselineMetric?.sessionCount ?? 0) <
            baseline.requiredSessionCount) {
          baselineMetric = null;
        }
      }
    }

    final selectedIndex = _selectedSessionIndex;
    final selectedSession =
        selectedIndex != null && selectedIndex < sessions.length
        ? sessions[selectedIndex]
        : null;
    final selectedVal = selectedIndex != null && selectedIndex < values.length
        ? values[selectedIndex]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Selected point readout
        if (selectedSession != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Session ${selectedIndex! + 1} (${formatSessionDate(selectedSession.startedAt)})',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  selectedVal != null
                      ? '${selectedVal.toStringAsFixed(1)} ${_selectedMetric.unit}'
                      : 'Unavailable',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                    color: selectedVal != null
                        ? colorScheme.primary
                        : colorScheme.error,
                  ),
                ),
              ],
            ),
          ),

        // Custom Paint Canvas
        SizedBox(
          height: 190,
          width: double.infinity,
          child: GestureDetector(
            onTapDown: (details) {
              final box = context.findRenderObject() as RenderBox?;
              if (box == null) return;
              final width = box.size.width - 32; // card padding
              final chartLeft = 36.0;
              final chartWidth = width - chartLeft - 12.0;
              final dx = details.localPosition.dx - chartLeft;
              if (dx >= 0 && chartWidth > 0) {
                final ratio = dx / chartWidth;
                final index = (ratio * (sessions.length - 1)).round().clamp(
                  0,
                  sessions.length - 1,
                );
                setState(() => _selectedSessionIndex = index);
              }
            },
            child: CustomPaint(
              painter: _LongitudinalPainter(
                values: values,
                sessionDates: sessions
                    .map((s) => '${s.startedAt.month}/${s.startedAt.day}')
                    .toList(growable: false),
                baselineMean: baselineMetric == null
                    ? null
                    : _scale(baselineMetric.mean),
                baselineStd: baselineMetric == null
                    ? null
                    : _scale(baselineMetric.standardDeviation),
                lineColor: colorScheme.primary,
                gridColor: semantic.chartGrid,
                labelColor: semantic.chartLabel,
                band1Color: colorScheme.primary.withValues(alpha: 0.14),
                band2Color: colorScheme.primary.withValues(alpha: 0.07),
                selectedIndex: _selectedSessionIndex,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Chart Legend
        _buildLegend(context, baselineMetric),
      ],
    );
  }

  Widget _buildLegend(BuildContext context, BaselineMetric? baselineMetric) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        _LegendItem(
          color: colorScheme.primary,
          label: 'Session Value',
          isLine: true,
        ),
        if (baselineMetric != null) ...<Widget>[
          _LegendItem(
            color: colorScheme.primary.withValues(alpha: 0.8),
            label:
                'Baseline Mean (${_scale(baselineMetric.mean).toStringAsFixed(1)})',
            isDashed: true,
          ),
          if (baselineMetric.standardDeviation > 0) ...<Widget>[
            _LegendItem(
              color: colorScheme.primary.withValues(alpha: 0.3),
              label:
                  '±1 SD (${_scale(baselineMetric.standardDeviation).toStringAsFixed(1)})',
              isRect: true,
            ),
            _LegendItem(
              color: colorScheme.primary.withValues(alpha: 0.15),
              label:
                  '±2 SD (${(_scale(baselineMetric.standardDeviation) * 2).toStringAsFixed(1)})',
              isRect: true,
            ),
          ] else
            Text(
              'Zero variance (all prior values identical)',
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
        ],
        _LegendItem(
          color: colorScheme.outline,
          label: 'Missing/Unavailable',
          isHollow: true,
        ),
      ],
    );
  }

  /// Baseline statistics are stored as load indices; mean load is shown in kPa.
  /// Only the mean-pressure metric is converted; cadence/stance are untouched.
  double _scale(double value) =>
      _selectedMetric == TrendMetric.meanLoad ? indexToKpa(value) : value;

  double? _valueForSession(WalkingSession session, TrendMetric metric) {
    return switch (metric) {
      TrendMetric.meanLoad => indexToKpa(session.metrics.meanLoad),
      TrendMetric.cadence =>
        session.metrics.gaitAnalysis.estimatedCadenceSpm ??
            session.metrics.cadenceStepsPerMinute,
      TrendMetric.stanceDuration =>
        session.metrics.gaitAnalysis.averageStanceDurationMs,
    };
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.isLine = false,
    this.isDashed = false,
    this.isRect = false,
    this.isHollow = false,
  });

  final Color color;
  final String label;
  final bool isLine;
  final bool isDashed;
  final bool isRect;
  final bool isHollow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget glyph;
    if (isRect) {
      glyph = Container(
        width: 12,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      );
    } else if (isDashed) {
      glyph = Container(width: 14, height: 2, color: color);
    } else if (isHollow) {
      glyph = Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.5),
        ),
      );
    } else {
      glyph = Container(
        width: 14,
        height: 2.5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        glyph,
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LongitudinalPainter extends CustomPainter {
  const _LongitudinalPainter({
    required this.values,
    required this.sessionDates,
    required this.baselineMean,
    required this.baselineStd,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
    required this.band1Color,
    required this.band2Color,
    this.selectedIndex,
  });

  final List<double?> values;
  final List<String> sessionDates;
  final double? baselineMean;
  final double? baselineStd;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;
  final Color band1Color;
  final Color band2Color;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 36.0;
    const top = 12.0;
    const right = 14.0;
    const bottom = 22.0;

    final chartRect = Rect.fromLTWH(
      left,
      top,
      size.width - left - right,
      size.height - top - bottom,
    );

    // Compute Y range
    final validValues = values.whereType<double>().toList(growable: false);
    var minY = validValues.isEmpty
        ? 0.0
        : validValues.reduce((a, b) => a < b ? a : b);
    var maxY = validValues.isEmpty
        ? 100.0
        : validValues.reduce((a, b) => a > b ? a : b);

    // Expand to cover baseline bands if present
    if (baselineMean != null) {
      final mean = baselineMean!;
      final std = baselineStd ?? 0.0;
      final bMin = (mean - 2 * std).clamp(0.0, double.infinity);
      final bMax = mean + 2 * std;
      if (bMin < minY) minY = bMin;
      if (bMax > maxY) maxY = bMax;
    }

    // Add 10% vertical padding
    var span = maxY - minY;
    if (span <= 0) span = 10.0;
    minY = (minY - span * 0.1).clamp(0.0, double.infinity);
    maxY = maxY + span * 0.1;
    span = maxY - minY;

    double yFor(double val) {
      final norm = (val - minY) / span;
      return chartRect.bottom - (norm * chartRect.height);
    }

    double xFor(int index) {
      if (values.length <= 1) return chartRect.center.dx;
      return chartRect.left + (index / (values.length - 1)) * chartRect.width;
    }

    // Draw horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    const divisions = 4;
    for (var i = 0; i <= divisions; i++) {
      final y = chartRect.bottom - (i / divisions) * chartRect.height;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );

      final val = minY + (i / divisions) * span;
      final textPainter = TextPainter(
        text: TextSpan(
          text: val.toStringAsFixed(0),
          style: TextStyle(color: labelColor, fontSize: 9.5),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(left - textPainter.width - 4, y - textPainter.height / 2),
      );
    }

    // Draw Baseline Bands if established
    if (baselineMean != null) {
      final mean = baselineMean!;
      final std = baselineStd ?? 0.0;

      if (std > 0) {
        // ±2 SD Band
        final top2 = yFor(mean + 2 * std)
            .clamp(chartRect.top, chartRect.bottom);
        final bottom2 = yFor(mean - 2 * std)
            .clamp(chartRect.top, chartRect.bottom);
        canvas.drawRect(
          Rect.fromLTRB(chartRect.left, top2, chartRect.right, bottom2),
          Paint()..color = band2Color,
        );

        // ±1 SD Band
        final top1 = yFor(mean + std).clamp(chartRect.top, chartRect.bottom);
        final bottom1 = yFor(mean - std).clamp(chartRect.top, chartRect.bottom);
        canvas.drawRect(
          Rect.fromLTRB(chartRect.left, top1, chartRect.right, bottom1),
          Paint()..color = band1Color,
        );
      }

      // Mean Line (dashed)
      final meanY = yFor(mean).clamp(chartRect.top, chartRect.bottom);
      final meanPaint = Paint()
        ..color = lineColor.withValues(alpha: 0.8)
        ..strokeWidth = 1.5;

      const dashWidth = 4.0;
      const dashSpace = 3.0;
      var curX = chartRect.left;
      while (curX < chartRect.right) {
        final nextX = (curX + dashWidth).clamp(chartRect.left, chartRect.right);
        canvas.drawLine(Offset(curX, meanY), Offset(nextX, meanY), meanPaint);
        curX += dashWidth + dashSpace;
      }
    }

    // Draw Trend Lines (NO interpolation across missing values)
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    Path? currentPath;
    for (var i = 0; i < values.length; i++) {
      final val = values[i];
      if (val != null) {
        final pt = Offset(xFor(i), yFor(val));
        if (currentPath == null) {
          currentPath = Path()..moveTo(pt.dx, pt.dy);
        } else {
          currentPath.lineTo(pt.dx, pt.dy);
        }
      } else {
        // Missing value: end current path segment to avoid misleading interpolation
        if (currentPath != null) {
          canvas.drawPath(currentPath, linePaint);
          currentPath = null;
        }
      }
    }
    if (currentPath != null) {
      canvas.drawPath(currentPath, linePaint);
    }

    // Draw Data Point Markers & X-Axis Labels
    final ptFillPaint = Paint()..color = lineColor;
    final ptBorderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final missingPaint = Paint()
      ..color = labelColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < values.length; i++) {
      final x = xFor(i);
      final val = values[i];

      if (val != null) {
        final y = yFor(val);
        final isSelected = selectedIndex == i;

        // Outer glow/highlight if selected
        if (isSelected) {
          canvas.drawCircle(
            Offset(x, y),
            7,
            Paint()..color = lineColor.withValues(alpha: 0.35),
          );
        }

        canvas.drawCircle(Offset(x, y), isSelected ? 4.5 : 3.5, ptFillPaint);
        canvas.drawCircle(Offset(x, y), isSelected ? 4.5 : 3.5, ptBorderPaint);
      } else {
        // Hollow circle at mid-grid for missing value
        final y = chartRect.bottom - 4;
        canvas.drawCircle(Offset(x, y), 3, missingPaint);
      }

      // X-Axis Date / Session Label (sparse if many sessions)
      final showLabel =
          values.length <= 8 ||
          i == 0 ||
          i == values.length - 1 ||
          (i % (values.length ~/ 4) == 0);

      if (showLabel && i < sessionDates.length) {
        final labelText = 'S${i + 1}';
        final textPainter = TextPainter(
          text: TextSpan(
            text: labelText,
            style: TextStyle(
              color: selectedIndex == i ? lineColor : labelColor,
              fontWeight: selectedIndex == i
                  ? FontWeight.bold
                  : FontWeight.normal,
              fontSize: 9.5,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(
          canvas,
          Offset(x - textPainter.width / 2, chartRect.bottom + 4),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LongitudinalPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.baselineMean != baselineMean ||
        oldDelegate.baselineStd != baselineStd ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.lineColor != lineColor;
  }
}
