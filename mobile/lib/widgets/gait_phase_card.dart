import 'package:flutter/material.dart';

import '../models/gait_analysis.dart';

/// Shows the loading and unloading phases around the detected peak.
class GaitPhaseCard extends StatelessWidget {
  const GaitPhaseCard({super.key, required this.gaitAnalysis});

  final GaitAnalysis gaitAnalysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final validCycles = gaitAnalysis.cycles
        .where((cycle) => cycle.isValid)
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
            // Header
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.timeline_outlined,
                    size: 18,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Gait Phase Breakdown',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        validCycles.isNotEmpty
                            ? 'Aggregated across ${validCycles.length} detected cycles'
                            : 'Cycle detection',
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
            const SizedBox(height: 14),

            if (validCycles.isEmpty)
              _buildEmptyState(context)
            else
              _buildPhaseContent(context, validCycles),

            const SizedBox(height: 14),
            // Mandatory disclaimer
            Text(
              'Simulator-derived phase estimates based on rearfoot contact thresholds; not clinical gait measurements.',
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

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'No complete gait cycles detected',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'At least 3 regular walking steps with sufficient rearfoot loading are required for cycle segmentation and phase breakdown.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseContent(
    BuildContext context,
    List<DetectedGaitCycle> validCycles,
  ) {
    // Calculate aggregated averages across valid cycles
    final cycleCount = validCycles.length;
    final totalLoadingMs = validCycles.fold<int>(
      0,
      (sum, c) => sum + c.loadingDurationMs,
    );
    final totalUnloadingMs = validCycles.fold<int>(
      0,
      (sum, c) => sum + c.unloadingDurationMs,
    );
    final totalStanceMs = validCycles.fold<int>(
      0,
      (sum, c) => sum + c.estimatedStanceDurationMs,
    );

    final avgLoadingMs = totalLoadingMs / cycleCount;
    final avgUnloadingMs = totalUnloadingMs / cycleCount;
    final avgStanceMs = totalStanceMs > 0
        ? totalStanceMs / cycleCount
        : (avgLoadingMs + avgUnloadingMs);

    final loadingPct = avgStanceMs > 0
        ? (avgLoadingMs / avgStanceMs * 100).clamp(0.0, 100.0)
        : 0.0;
    final unloadingPct = avgStanceMs > 0
        ? (avgUnloadingMs / avgStanceMs * 100).clamp(0.0, 100.0)
        : 0.0;

    // Colors for the stacked bar
    const loadingColor = Color(0xFF2A7DE1); // Medical blue
    const unloadingColor = Color(0xFFEA580C); // Warm coral

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Stacked horizontal bar
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 18,
            child: Row(
              children: <Widget>[
                if (loadingPct > 0)
                  Expanded(
                    flex: (loadingPct * 10).round().clamp(1, 1000),
                    child: Container(
                      color: loadingColor,
                      alignment: Alignment.center,
                    ),
                  ),
                if (unloadingPct > 0)
                  Expanded(
                    flex: (unloadingPct * 10).round().clamp(1, 1000),
                    child: Container(
                      color: unloadingColor,
                      alignment: Alignment.center,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Phase Breakdown Legend & Durations
        _PhaseLegendRow(
          color: loadingColor,
          phaseName: 'Loading',
          phaseSubtext: 'Initial contact to peak load',
          durationMs: avgLoadingMs.round(),
          percentage: loadingPct,
        ),
        const SizedBox(height: 6),
        _PhaseLegendRow(
          color: unloadingColor,
          phaseName: 'Unloading',
          phaseSubtext: 'Peak load to foot lift',
          durationMs: avgUnloadingMs.round(),
          percentage: unloadingPct,
        ),

        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 12),

        // Stance duration and cadence
        Row(
          children: <Widget>[
            Expanded(
              child: _MetricTile(
                label: 'Mean stance',
                value: '${avgStanceMs.round()} ms',
                icon: Icons.timer_outlined,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: 'Cadence',
                value: gaitAnalysis.estimatedCadenceSpm != null
                    ? '${gaitAnalysis.estimatedCadenceSpm!.toStringAsFixed(0)} spm'
                    : '—',
                icon: Icons.speed_outlined,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PhaseLegendRow extends StatelessWidget {
  const _PhaseLegendRow({
    required this.color,
    required this.phaseName,
    required this.phaseSubtext,
    required this.durationMs,
    required this.percentage,
  });

  final Color color;
  final String phaseName;
  final String phaseSubtext;
  final int durationMs;
  final double percentage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                phaseName,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
              Text(
                phaseSubtext,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
        Text(
          '$durationMs ms (${percentage.toStringAsFixed(1)}%)',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
                Text(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
