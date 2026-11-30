import 'package:flutter/material.dart';

import '../models/personal_baseline.dart';
import '../models/walking_session.dart';
import '../services/personal_baseline_service.dart';
import '../utils/pressure_units.dart';

/// Compact card on the session summary screen that compares the completed
/// session against the user's local personal baseline (requiring at least 5
/// valid prior sessions).
class BaselineSummaryCard extends StatelessWidget {
  const BaselineSummaryCard({
    super.key,
    required this.session,
    required this.history,
  });

  final WalkingSession session;
  final Iterable<WalkingSession> history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    const baselineService = PersonalBaselineService();
    final demo = baselineService.walkingDemoFor(session);
    final demoProgress = demo == null
        ? null
        : baselineService.walkingDemoProgress(history);
    final progress =
        demoProgress?[demo] ?? baselineService.progressFor(session, history);
    final comparison = baselineService.compareMeanLoad(session, history);

    final isEstablished = progress.isEstablished;
    final count = progress.sessionCount;
    final requiredCount = progress.requiredSessionCount;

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
                    color: isEstablished
                        ? colorScheme.primaryContainer
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isEstablished
                        ? Icons.verified_user_outlined
                        : Icons.hourglass_top_outlined,
                    size: 18,
                    color: isEstablished
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isEstablished
                            ? 'Personal Baseline Reference'
                            : 'Establishing Personal Baseline',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (demo != null)
                        Text(demo.label, style: theme.textTheme.bodyMedium),
                      Text(
                        isEstablished
                            ? '$count valid sessions recorded for this walking demo'
                            : '$count of $requiredCount valid sessions recorded',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isEstablished)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$count / $requiredCount',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            if (!isEstablished)
              _buildProgressView(context, count, requiredCount)
            else if (comparison != null)
              _buildComparisonView(context, comparison, comparison.baseline)
            else
              Text(
                'Comparing this recording requires $requiredCount valid sessions saved before it.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),

            if (comparison != null)
              Text(
                'Calculated from ${comparison.baseline.sessionCount} prior valid sessions',
              ),
            if (demoProgress != null) ...[
              const SizedBox(height: 12),
              const Divider(),
              Text('Other walking demos', style: theme.textTheme.labelLarge),
              for (final entry in demoProgress.entries)
                if (entry.key != demo)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Expanded(child: Text(entry.key.label)),
                        Text(
                          entry.value.isEstablished
                              ? 'Ready'
                              : '${entry.value.sessionCount}/${entry.value.requiredSessionCount}',
                        ),
                      ],
                    ),
                  ),
            ],
            const SizedBox(height: 12),
            // Limitation explanation
            Text(
              isEstablished
                  ? 'This is a personal reference, not a clinical norm or diagnosis.'
                  : 'Only valid recordings of this walking demo count toward your baseline.',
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

  Widget _buildProgressView(
    BuildContext context,
    int count,
    int requiredCount,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = (count / requiredCount).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'To build your baseline, record ${(requiredCount - count).clamp(0, requiredCount)} more valid walking session${requiredCount - count == 1 ? '' : 's'} using the same walking demo.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonView(
    BuildContext context,
    BaselineComparison comparison,
    PersonalBaseline baseline,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final sessionMean = comparison.value;
    final baselineMetric = baseline.metrics['Mean load index'];
    final baselineMean = baselineMetric?.mean ?? 0.0;
    final pctDiff = comparison.percentDifference;
    final zScore = comparison.standardDeviationsFromBaseline;
    final isDeviation = comparison.isUnusualComparedWithBaseline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Session Mean Load',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatPressure(sessionMean),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Baseline Mean',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatPressure(baselineMean),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Deviation pill / result
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDeviation
                ? const Color(0xFFFEF3C7) // Amber alert
                : colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDeviation
                  ? const Color(0xFFF59E0B)
                  : colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                isDeviation
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline,
                size: 16,
                color: isDeviation
                    ? const Color(0xFFB45309)
                    : const Color(0xFF16A34A),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isDeviation
                      ? 'Notable deviation (${zScore != null ? "${zScore > 0 ? "+" : ""}${zScore.toStringAsFixed(1)} SD" : ">= 2 SD"})'
                      : 'Consistent with baseline (${pctDiff != null ? "${pctDiff >= 0 ? "+" : ""}${pctDiff.toStringAsFixed(1)}%" : "normal"})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDeviation
                        ? const Color(0xFFB45309)
                        : colorScheme.onSurface,
                  ),
                ),
              ),
              if (zScore != null)
                Text(
                  '${zScore >= 0 ? "+" : ""}${zScore.toStringAsFixed(1)} SD',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    color: isDeviation
                        ? const Color(0xFFB45309)
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
