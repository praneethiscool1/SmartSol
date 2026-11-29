import 'package:flutter/material.dart';

import '../models/sensor_zone.dart';
import '../utils/pressure_units.dart';
import 'foot_pressure_map.dart';

/// Displays the session-average load distribution across all eight canonical
/// plantar sensor zones. Supports switching between a horizontal bar ranking
/// and a foot silhouette heatmap.
class ZoneDistributionCard extends StatefulWidget {
  const ZoneDistributionCard({
    super.key,
    required this.averageByZone,
    this.initialViewMode = ZoneDistributionViewMode.bars,
    this.isSimulated = true,
  });

  /// Load indices (0–100, shown to the user as demo kPa) keyed by
  /// [SensorZone]. Callers should pass per-zone PEAKS, not session averages.
  final Map<SensorZone, double> averageByZone;
  final bool isSimulated;

  /// Default view mode when rendered.
  final ZoneDistributionViewMode initialViewMode;

  @override
  State<ZoneDistributionCard> createState() => _ZoneDistributionCardState();
}

enum ZoneDistributionViewMode { bars, silhouette }

class _ZoneDistributionCardState extends State<ZoneDistributionCard> {
  late ZoneDistributionViewMode _viewMode;

  @override
  void initState() {
    super.initState();
    _viewMode = widget.initialViewMode;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Canonical ordering of all eight zones
    final zones = SensorZone.values;

    // Convert map to contiguous loads array for silhouette view
    final loads = zones
        .map((z) => (widget.averageByZone[z] ?? 0.0).clamp(0.0, 100.0))
        .toList(growable: false);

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
            // Header with title and segmented view toggle
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.bar_chart_outlined,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Eight-zone loading distribution',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ZoneDistributionViewMode>(
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: WidgetStateProperty.all(
                    theme.textTheme.labelSmall?.copyWith(fontSize: 11),
                  ),
                ),
                segments: const <ButtonSegment<ZoneDistributionViewMode>>[
                  ButtonSegment<ZoneDistributionViewMode>(
                    value: ZoneDistributionViewMode.bars,
                    label: Text('Bars'),
                    icon: Icon(Icons.table_rows_outlined, size: 14),
                  ),
                  ButtonSegment<ZoneDistributionViewMode>(
                    value: ZoneDistributionViewMode.silhouette,
                    label: Text('Map'),
                    icon: Icon(Icons.layers_outlined, size: 14),
                  ),
                ],
                selected: <ZoneDistributionViewMode>{_viewMode},
                onSelectionChanged: (selection) {
                  setState(() => _viewMode = selection.first);
                },
              ),
            ),
            const SizedBox(height: 12),

            // View mode content
            if (_viewMode == ZoneDistributionViewMode.bars)
              Column(
                children: zones
                    .map((zone) {
                      final loadVal = (widget.averageByZone[zone] ?? 0.0).clamp(
                        0.0,
                        100.0,
                      );
                      final ratio = loadVal / 100.0;

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 6,
                                    runSpacing: 2,
                                    children: <Widget>[
                                      Text(
                                        zone.plainLabel,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme
                                              .surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          _regionLabel(zone),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                fontSize: 9.5,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatSessionPressure(
                                    loadVal,
                                    isSimulated: widget.isSimulated,
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                    fontSize: 12.5,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 7,
                                backgroundColor:
                                    colorScheme.surfaceContainerHighest,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  _barColor(ratio, colorScheme),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    })
                    .toList(growable: false),
              )
            else
              Center(
                child: SizedBox(
                  height: 220,
                  child: FootPressureMap(
                    loads: loads,
                    showTrajectory: false,
                    showHeatmap: true,
                    showValues: widget.isSimulated,
                  ),
                ),
              ),

            const SizedBox(height: 12),
            Text(
              widget.isSimulated ? 'Simulated peak pressure per zone (kPa).' : 'Peak load index per zone (0-100). No pressure calibration.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _regionLabel(SensorZone zone) {
    switch (zone) {
      case SensorZone.heelMedial:
      case SensorZone.heelLateral:
        return 'Heel';
      case SensorZone.midfootLateral:
        return 'Midfoot';
      case SensorZone.mth1:
      case SensorZone.mth2_3:
      case SensorZone.mth5:
        return 'Ball of foot';
      case SensorZone.bigToe:
      case SensorZone.toes2_4:
        return 'Toes';
    }
  }

  /// Same colour ramp as the foot map and legend, so colours always agree.
  Color _barColor(double ratio, ColorScheme colorScheme) =>
      pressureColor(ratio);
}
