import 'package:flutter/material.dart';

import '../models/personal_baseline.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../services/personal_baseline_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pressure_units.dart';

/// Comprehensive session comparison screen for two historical walking sessions.
class SessionComparisonScreen extends StatelessWidget {
  const SessionComparisonScreen({
    super.key,
    required this.sessionA,
    required this.sessionB,
    required this.history,
  });

  final WalkingSession sessionA;
  final WalkingSession sessionB;
  final Iterable<WalkingSession> history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.semanticColors;

    // Determine chronological order: older vs newer
    final isABeforeB = sessionA.startedAt.isBefore(sessionB.startedAt);
    final older = isABeforeB ? sessionA : sessionB;
    final newer = isABeforeB ? sessionB : sessionA;

    // Compatibility & quality checks
    final hasIncompatibleModes = older.isSimulated != newer.isSimulated;
    final allQualityFlags = <String>{
      ...older.metrics.qualityFlags,
      ...newer.metrics.qualityFlags,
    }.toList(growable: false);

    // Personal baseline calculation for the primary modality
    const baselineService = PersonalBaselineService();
    final baseline = baselineService.build(
      PersonalBaselineService.contextsMatch(older, newer)
          ? baselineService.priorSessionsFor(older, history)
          : const <WalkingSession>[],
      isSimulated: newer.isSimulated,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Session Comparison')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            if (!PersonalBaselineService.contextsMatch(older, newer))
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Different recording contexts or scenarios. Direct comparison is exploratory; a shared personal baseline is not applied.',
                  ),
                ),
              ),
            // Session Identification Header Card
            _buildSessionIdHeader(context, older, newer),
            const SizedBox(height: 12),

            // Incompatible Modes Warning Banner
            if (hasIncompatibleModes) ...<Widget>[
              _buildIncompatibleModesBanner(context, semantic),
              const SizedBox(height: 12),
            ],

            // Quality Flags Banner
            if (allQualityFlags.isNotEmpty) ...<Widget>[
              _buildQualityFlagsBanner(context, allQualityFlags, semantic),
              const SizedBox(height: 12),
            ],

            // Section A: Overview Comparison
            _buildOverviewCard(context, older, newer),
            const SizedBox(height: 16),

            // Section B: Eight-Zone Plantar Loading Comparison
            _buildEightZoneCard(context, older, newer),
            const SizedBox(height: 16),

            // Section C: Regional Loading Comparison
            _buildRegionalCard(context, older, newer),
            const SizedBox(height: 16),

            // Section D: Gait-Pattern Comparison
            _buildGaitCard(context, older, newer),
            const SizedBox(height: 16),

            // Section E: Baseline Context Card
            _buildBaselineContextCard(context, older, newer, baseline),
            const SizedBox(height: 16),

            // Non-clinical disclaimer notice
            Text(
              'Simulated demo pressure in kPa (approximate, not calibrated). Comparison shows within-person variation and is not a clinical assessment or diagnosis.',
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

  // ───────────────────────────────────────────────────────────────────────────
  // Header & Banners
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildSessionIdHeader(
    BuildContext context,
    WalkingSession older,
    WalkingSession newer,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _buildSessionHeaderColumn(
                context,
                title: 'Session ${older.id ?? 1}',
                tag: 'Older',
                date: formatSessionDate(older.startedAt),
                isSimulated: older.isSimulated,
                accentColor: colorScheme.primary,
              ),
            ),
            Container(
              height: 44,
              width: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              margin: const EdgeInsets.symmetric(horizontal: 10),
            ),
            Expanded(
              child: _buildSessionHeaderColumn(
                context,
                title: 'Session ${newer.id ?? 2}',
                tag: 'Newer',
                date: formatSessionDate(newer.startedAt),
                isSimulated: newer.isSimulated,
                accentColor: colorScheme.tertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionHeaderColumn(
    BuildContext context, {
    required String title,
    required String tag,
    required String date,
    required bool isSimulated,
    required Color accentColor,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                tag,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          date,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          isSimulated ? 'Simulated data' : 'Recorded physical',
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildIncompatibleModesBanner(
    BuildContext context,
    AppSemanticColors semantic,
  ) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: semantic.warningBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: semantic.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: semantic.warningText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Incompatible data modes',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: semantic.warningText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Comparing simulated demonstration data with physical sensor data. Differences reflect modality differences rather than physical change.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.warningText.withValues(alpha: 0.9),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQualityFlagsBanner(
    BuildContext context,
    List<String> flags,
    AppSemanticColors semantic,
  ) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: semantic.warningBackground.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: semantic.warningBorder.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.info_outline, size: 16, color: semantic.warningText),
              const SizedBox(width: 6),
              Text(
                'Data quality notices (${flags.length})',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: semantic.warningText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...flags
              .take(3)
              .map(
                (flag) => Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    '• $flag',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 10.5,
                      color: semantic.warningText.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Section A: Overview Comparison
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildOverviewCard(
    BuildContext context,
    WalkingSession older,
    WalkingSession newer,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final olderCadence = older.metrics.cadenceStepsPerMinute;
    final newerCadence = newer.metrics.cadenceStepsPerMinute;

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
            _buildCardHeader(
              context,
              icon: Icons.dashboard_outlined,
              title: 'Session overview comparison',
            ),
            const SizedBox(height: 12),

            _buildComparisonRow(
              context,
              label: 'Active duration',
              olderText: formatDuration(older.activeDuration),
              newerText: formatDuration(newer.activeDuration),
              diffText: _durationDiff(
                older.activeDuration,
                newer.activeDuration,
              ),
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Sample frames',
              olderText: '${older.metrics.sampleCount}',
              newerText: '${newer.metrics.sampleCount}',
              diffText: _numDiff(
                older.metrics.sampleCount.toDouble(),
                newer.metrics.sampleCount.toDouble(),
                decimals: 0,
              ),
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Estimated steps',
              olderText: '${older.metrics.estimatedSteps}',
              newerText: '${newer.metrics.estimatedSteps}',
              diffText: _numDiff(
                older.metrics.estimatedSteps.toDouble(),
                newer.metrics.estimatedSteps.toDouble(),
                decimals: 0,
              ),
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Cadence',
              olderText: olderCadence != null
                  ? '${olderCadence.toStringAsFixed(1)} spm'
                  : 'Unavailable',
              newerText: newerCadence != null
                  ? '${newerCadence.toStringAsFixed(1)} spm'
                  : 'Unavailable',
              diffText: (olderCadence != null && newerCadence != null)
                  ? _numDiff(olderCadence, newerCadence, unit: 'spm')
                  : 'N/A',
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Mean pressure',
              olderText: formatPressure(older.metrics.meanLoad),
              newerText: formatPressure(newer.metrics.meanLoad),
              diffText: _numDiff(
                indexToKpa(older.metrics.meanLoad),
                indexToKpa(newer.metrics.meanLoad),
                decimals: 0,
                unit: 'kPa',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Section B: Eight-Zone Plantar Loading Comparison
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildEightZoneCard(
    BuildContext context,
    WalkingSession older,
    WalkingSession newer,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final zones = SensorZone.values;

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
            _buildCardHeader(
              context,
              icon: Icons.bar_chart_outlined,
              title: 'Eight-zone load comparison',
              subtitle: 'Peak pressure (kPa) per anatomical zone',
            ),
            const SizedBox(height: 14),

            // Bar Legend
            Row(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'Older (S${older.id ?? 1})',
                  style: theme.textTheme.labelSmall?.copyWith(fontSize: 10.5),
                ),
                const SizedBox(width: 14),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: colorScheme.tertiary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'Newer (S${newer.id ?? 2})',
                  style: theme.textTheme.labelSmall?.copyWith(fontSize: 10.5),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Canonical Zone Rows
            ...zones.map((zone) {
              final oldVal = older.metrics.maximumByZone[zone] ?? 0.0;
              final newVal = newer.metrics.maximumByZone[zone] ?? 0.0;
              final diff = indexToKpa(newVal - oldVal);
              final pctDiff = oldVal > 0 ? ((newVal - oldVal) / oldVal * 100) : null;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            zone.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Text(
                          '${diff >= 0 ? "+" : ""}${diff.toStringAsFixed(0)} kPa (${pctDiff != null ? "${pctDiff >= 0 ? "+" : ""}${pctDiff.toStringAsFixed(1)}%" : "N/A"})',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: diff == 0
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Older Session Bar
                    _buildZoneProgressBar(
                      context,
                      val: oldVal,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 3),

                    // Newer Session Bar
                    _buildZoneProgressBar(
                      context,
                      val: newVal,
                      color: colorScheme.tertiary,
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildZoneProgressBar(
    BuildContext context, {
    required double val,
    required Color color,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final ratio = (val / 100.0).clamp(0.0, 1.0);

    return Row(
      children: <Widget>[
        Expanded(
          child: Stack(
            children: <Widget>[
              Container(
                height: 7,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.5,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              FractionallySizedBox(
                widthFactor: ratio,
                child: Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 32,
          child: Text(
            val.toStringAsFixed(1),
            textAlign: TextAlign.end,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Section C: Regional Loading Comparison
  // ───────────────────────────────────────────────────────────────────────────

  /// Highest zone load index (0–100) reached in a foot region.
  double _regionPeakIndex(WalkingSession session, String region) {
    final zones = switch (region) {
      'Rearfoot' => const <SensorZone>[
        SensorZone.heelMedial,
        SensorZone.heelLateral,
      ],
      'Midfoot' => const <SensorZone>[SensorZone.midfootLateral],
      _ => const <SensorZone>[
        SensorZone.mth1,
        SensorZone.mth2_3,
        SensorZone.mth5,
        SensorZone.bigToe,
        SensorZone.toes2_4,
      ],
    };
    return zones
        .map((z) => session.metrics.maximumByZone[z] ?? 0.0)
        .fold<double>(0.0, (a, b) => a > b ? a : b);
  }

  Widget _buildRegionalCard(
    BuildContext context,
    WalkingSession older,
    WalkingSession newer,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    const regions = <String>['Rearfoot', 'Midfoot', 'Forefoot'];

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
            _buildCardHeader(
              context,
              icon: Icons.pie_chart_outline,
              title: 'Regional load comparison',
              subtitle: 'Peak pressure (kPa) in the heel, midfoot, and forefoot',
            ),
            const SizedBox(height: 12),

            ...regions.map((region) {
              final oldVal = indexToKpa(_regionPeakIndex(older, region));
              final newVal = indexToKpa(_regionPeakIndex(newer, region));
              final diff = newVal - oldVal;
              final pctDiff = oldVal > 0 ? (diff / oldVal * 100) : null;

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          region,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            'S${older.id ?? 1}: ${oldVal.toStringAsFixed(0)}  →  S${newer.id ?? 2}: ${newVal.toStringAsFixed(0)} kPa',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${diff >= 0 ? "+" : ""}${diff.toStringAsFixed(0)} kPa (${pctDiff != null ? "${pctDiff >= 0 ? "+" : ""}${pctDiff.toStringAsFixed(1)}%" : "N/A"})',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w800,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Section D: Gait-Pattern Comparison
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildGaitCard(
    BuildContext context,
    WalkingSession older,
    WalkingSession newer,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final oldGait = older.metrics.gaitAnalysis;
    final newGait = newer.metrics.gaitAnalysis;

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
            _buildCardHeader(
              context,
              icon: Icons.directions_walk,
              title: 'Gait pattern comparison',
              subtitle: 'Heel-strike triggered loading cycle estimates',
            ),
            const SizedBox(height: 12),

            _buildComparisonRow(
              context,
              label: 'Detected cycles',
              olderText: '${oldGait.cycleCount}',
              newerText: '${newGait.cycleCount}',
              diffText: _numDiff(
                oldGait.cycleCount.toDouble(),
                newGait.cycleCount.toDouble(),
                decimals: 0,
              ),
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Average stance',
              olderText: oldGait.averageStanceDurationMs != null
                  ? '${oldGait.averageStanceDurationMs!.round()} ms'
                  : 'Unavailable',
              newerText: newGait.averageStanceDurationMs != null
                  ? '${newGait.averageStanceDurationMs!.round()} ms'
                  : 'Unavailable',
              diffText:
                  (oldGait.averageStanceDurationMs != null &&
                      newGait.averageStanceDurationMs != null)
                  ? _numDiff(
                      oldGait.averageStanceDurationMs!,
                      newGait.averageStanceDurationMs!,
                      decimals: 0,
                      unit: 'ms',
                    )
                  : 'N/A',
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Loading duration',
              olderText: oldGait.averageLoadingDurationMs != null
                  ? '${oldGait.averageLoadingDurationMs!.round()} ms'
                  : 'Unavailable',
              newerText: newGait.averageLoadingDurationMs != null
                  ? '${newGait.averageLoadingDurationMs!.round()} ms'
                  : 'Unavailable',
              diffText:
                  (oldGait.averageLoadingDurationMs != null &&
                      newGait.averageLoadingDurationMs != null)
                  ? _numDiff(
                      oldGait.averageLoadingDurationMs!,
                      newGait.averageLoadingDurationMs!,
                      decimals: 0,
                      unit: 'ms',
                    )
                  : 'N/A',
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Unloading duration',
              olderText: oldGait.averageUnloadingDurationMs != null
                  ? '${oldGait.averageUnloadingDurationMs!.round()} ms'
                  : 'Unavailable',
              newerText: newGait.averageUnloadingDurationMs != null
                  ? '${newGait.averageUnloadingDurationMs!.round()} ms'
                  : 'Unavailable',
              diffText:
                  (oldGait.averageUnloadingDurationMs != null &&
                      newGait.averageUnloadingDurationMs != null)
                  ? _numDiff(
                      oldGait.averageUnloadingDurationMs!,
                      newGait.averageUnloadingDurationMs!,
                      decimals: 0,
                      unit: 'ms',
                    )
                  : 'N/A',
            ),
            const Divider(height: 16),

            // Mid-Stance: honestly presented as Not Detected
            _buildComparisonRow(
              context,
              label: 'Mid-stance duration',
              olderText: 'Not detected',
              newerText: 'Not detected',
              diffText: 'N/A',
              subtext: 'Not independently detected by single-peak model',
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Step interval variability',
              olderText: oldGait.stepIntervalVariabilityPercent != null
                  ? '${oldGait.stepIntervalVariabilityPercent!.toStringAsFixed(1)}%'
                  : 'Unavailable',
              newerText: newGait.stepIntervalVariabilityPercent != null
                  ? '${newGait.stepIntervalVariabilityPercent!.toStringAsFixed(1)}%'
                  : 'Unavailable',
              diffText:
                  (oldGait.stepIntervalVariabilityPercent != null &&
                      newGait.stepIntervalVariabilityPercent != null)
                  ? _numDiff(
                      oldGait.stepIntervalVariabilityPercent!,
                      newGait.stepIntervalVariabilityPercent!,
                      decimals: 1,
                      unit: '%',
                    )
                  : 'N/A',
            ),
            const Divider(height: 16),

            _buildComparisonRow(
              context,
              label: 'Peak load variability',
              olderText: oldGait.peakLoadVariabilityPercent != null
                  ? '${oldGait.peakLoadVariabilityPercent!.toStringAsFixed(1)}%'
                  : 'Unavailable',
              newerText: newGait.peakLoadVariabilityPercent != null
                  ? '${newGait.peakLoadVariabilityPercent!.toStringAsFixed(1)}%'
                  : 'Unavailable',
              diffText:
                  (oldGait.peakLoadVariabilityPercent != null &&
                      newGait.peakLoadVariabilityPercent != null)
                  ? _numDiff(
                      oldGait.peakLoadVariabilityPercent!,
                      newGait.peakLoadVariabilityPercent!,
                      decimals: 1,
                      unit: '%',
                    )
                  : 'N/A',
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Section E: Baseline Context Card
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildBaselineContextCard(
    BuildContext context,
    WalkingSession older,
    WalkingSession newer,
    PersonalBaseline baseline,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!baseline.isEstablished) {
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
              _buildCardHeader(
                context,
                icon: Icons.hourglass_top_outlined,
                title: 'Personal baseline context',
                subtitle:
                    'Requires at least 5 valid sessions of the same modality',
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Baseline progress',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${baseline.sessionCount}/${baseline.requiredSessionCount} valid sessions',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (baseline.sessionCount / baseline.requiredSessionCount)
                      .clamp(0.0, 1.0),
                  minHeight: 5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Personal baseline is not yet established. Session deviations and reference bands will become available after recording at least 5 valid sessions.',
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

    // Baseline is established: show statistics & deviations
    const baselineService = PersonalBaselineService();
    final oldComp = baselineService.compareValueWithBaseline(
      older.metrics.meanLoad,
      'Mean load index',
      baseline,
    );
    final newComp = baselineService.compareValueWithBaseline(
      newer.metrics.meanLoad,
      'Mean load index',
      baseline,
    );
    final meanMetric = baseline.metrics['Mean load index'];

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
            _buildCardHeader(
              context,
              icon: Icons.verified_user_outlined,
              title: 'Personal baseline context',
              subtitle:
                  'Calculated from ${baseline.sessionCount} prior valid sessions',
            ),
            const SizedBox(height: 12),

            if (meanMetric != null) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Baseline Mean Pressure',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Mean (μ): ${formatPressure(meanMetric.mean)} • SD (σ): ${formatPressure(meanMetric.standardDeviation)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (meanMetric.standardDeviation > 0) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        '±1 SD band: [${(meanMetric.mean - meanMetric.standardDeviation).clamp(0.0, 100.0).toStringAsFixed(1)} – ${(meanMetric.mean + meanMetric.standardDeviation).clamp(0.0, 100.0).toStringAsFixed(1)}]',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 10.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Older Session Deviation
            _buildBaselineDeviationRow(
              context,
              sessionLabel: 'Older (S${older.id ?? 1})',
              comparison: oldComp,
            ),
            const Divider(height: 16),

            // Newer Session Deviation
            _buildBaselineDeviationRow(
              context,
              sessionLabel: 'Newer (S${newer.id ?? 2})',
              comparison: newComp,
            ),
            const SizedBox(height: 8),

            Text(
              'Within-subject reference distribution. Deviations indicate relative variability from prior recordings, not injury or clinical normality.',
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

  Widget _buildBaselineDeviationRow(
    BuildContext context, {
    required String sessionLabel,
    required BaselineComparison? comparison,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (comparison == null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Text(sessionLabel, style: theme.textTheme.bodyMedium),
          ),
          Text('No deviation data', style: theme.textTheme.bodySmall),
        ],
      );
    }

    final z = comparison.standardDeviationsFromBaseline;
    final pct = comparison.percentDifference;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            sessionLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              z != null
                  ? '${z >= 0 ? "+" : ""}${z.toStringAsFixed(2)} SD from baseline'
                  : 'Zero SD (identical)',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: (z != null && z.abs() >= 2.0)
                    ? colorScheme.tertiary
                    : colorScheme.onSurface,
              ),
            ),
            if (pct != null)
              Text(
                '${pct >= 0 ? "+" : ""}${pct.toStringAsFixed(1)}% vs mean',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 10.5,
                ),
              ),
          ],
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Shared Layout Helpers
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildCardHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: colorScheme.onPrimaryContainer),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonRow(
    BuildContext context, {
    required String label,
    required String olderText,
    required String newerText,
    required String diffText,
    String? subtext,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Expanded(
              flex: 4,
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                olderText,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 3,
              child: Text(
                newerText,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 3,
              child: Text(
                diffText,
                textAlign: TextAlign.end,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                  color: colorScheme.primary,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        if (subtext != null) ...<Widget>[
          const SizedBox(height: 2),
          Text(
            subtext,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
        ],
      ],
    );
  }

  String _numDiff(
    double oldVal,
    double newVal, {
    int decimals = 1,
    String? unit,
  }) {
    final diff = newVal - oldVal;
    final sign = diff >= 0 ? '+' : '';
    final unitStr = unit != null ? ' $unit' : '';
    final pctStr = oldVal > 0
        ? ' ($sign${(diff / oldVal * 100).toStringAsFixed(1)}%)'
        : '';
    return '$sign${diff.toStringAsFixed(decimals)}$unitStr$pctStr';
  }

  String _durationDiff(Duration oldD, Duration newD) {
    final diffMs = newD.inMilliseconds - oldD.inMilliseconds;
    final sign = diffMs >= 0 ? '+' : '-';
    final absD = Duration(milliseconds: diffMs.abs());
    final oldMs = oldD.inMilliseconds;
    final pctStr = oldMs > 0
        ? ' (${diffMs >= 0 ? "+" : ""}${(diffMs / oldMs * 100).toStringAsFixed(1)}%)'
        : '';
    return '$sign${formatDuration(absD)}$pctStr';
  }
}
