import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/personal_baseline.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../services/demo_sensor_data_source.dart';
import '../services/personal_baseline_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pressure_units.dart';
import '../widgets/demo_banner.dart';
import '../widgets/recovery_card.dart';
import '../widgets/foot_pressure_map.dart';
import '../widgets/pressure_legend.dart';
import '../widgets/pressure_mat_panel.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenLiveSession,
    required this.onOpenSession,
    this.onNavigateToTab,
  });

  final SessionController controller;
  final Future<void> Function() onOpenLiveSession;
  final Future<void> Function(WalkingSession session) onOpenSession;
  final void Function(int tabIndex)? onNavigateToTab;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final sessions = controller.history;
        final recentSessions = sessions.take(3).toList();
        final latest = sessions.isEmpty ? null : sessions.first;
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;

        // Cumulative statistics
        final totalSessions = sessions.length;
        final totalSteps = sessions.fold<int>(
          0,
          (sum, s) => sum + s.metrics.estimatedSteps,
        );
        final totalSeconds = sessions.fold<int>(
          0,
          (sum, s) => sum + s.activeDuration.inSeconds,
        );
        // Typical peak load across sessions (falls back to the mean for
        // older sessions that stored no peak).
        final averagePeak = totalSessions == 0
            ? 0.0
            : sessions.fold<double>(
                    0,
                    (sum, s) =>
                        sum +
                        (s.metrics.peakLoad > 0
                            ? s.metrics.peakLoad
                            : s.metrics.meanLoad),
                  ) /
                  totalSessions;

        // Baseline computation
        final baseline = const PersonalBaselineService().build(
          latest == null
              ? sessions
              : sessions.where(
                  (s) => PersonalBaselineService.contextsMatch(s, latest),
                ),
          isSimulated: true,
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: <Widget>[
            RecoveryCard(controller: controller),
            const DemoBanner(),
            const SizedBox(height: 16),

            // Identity & Header
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.monitor_heart_outlined,
                    color: colorScheme.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'SmartSol Plantar Monitor',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        latest != null
                            ? 'Last demo: ${formatSessionDate(latest.startedAt)}'
                            : 'Explore eight zones of foot load',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                _SensorStatusBadge(hasActive: controller.hasActiveSession),
              ],
            ),
            const SizedBox(height: 18),

            // Hero: the pressure mat
            _HeroMat(
              controller: controller,
              latest: latest,
              onOpenLiveSession: onOpenLiveSession,
            ),
            const SizedBox(height: 20),

            OutlinedButton.icon(
              onPressed: () async {
                final example = await buildExampleSession();
                if (context.mounted) await onOpenSession(example);
              },
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Try an example'),
            ),
            const SizedBox(height: 12),

            // Key Metrics Overview (3 metrics)
            Row(
              children: <Widget>[
                Expanded(
                  child: _StatMetricTile(
                    label: 'Sessions',
                    value: totalSessions.toString(),
                    unit: 'recorded',
                    icon: Icons.history,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatMetricTile(
                    label: 'Steps',
                    value: totalSteps.toString(),
                    unit: '${(totalSeconds / 60).toStringAsFixed(1)} min',
                    icon: Icons.directions_walk,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatMetricTile(
                    label: 'Typical peak',
                    value: averagePeak > 0
                        ? formatPressureValue(averagePeak)
                        : '—',
                    unit: 'kPa',
                    icon: Icons.compress,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Personal Baseline Section
            _PersonalBaselineCard(baseline: baseline),
            const SizedBox(height: 24),

            // Recent Session Activity
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Recent sessions', style: theme.textTheme.titleMedium),
                if (sessions.length > 3 && onNavigateToTab != null)
                  TextButton(
                    onPressed: () => onNavigateToTab!(1),
                    child: const Text('View all'),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            if (recentSessions.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.directions_walk_outlined,
                        size: 36,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.6,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No recorded sessions yet',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap "Start walking session" to record simulated sensor frames and establish your local baseline.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...recentSessions.map(
                (session) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.directions_walk,
                          color: colorScheme.primary,
                          size: 22,
                        ),
                      ),
                      title: Text(
                        formatSessionDate(session.startedAt),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${formatDuration(session.activeDuration)} • ${session.metrics.estimatedSteps} steps • Peak ${formatPressure(session.metrics.peakLoad > 0 ? session.metrics.peakLoad : session.metrics.meanLoad)}',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => onOpenSession(session),
                    ),
                  ),
                ),
              ),

            // Navigation shortcuts
            if (onNavigateToTab != null) ...<Widget>[
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => onNavigateToTab!(1),
                      icon: const Icon(Icons.list_alt, size: 18),
                      label: const Text('History'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => onNavigateToTab!(2),
                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: const Text('Insights'),
                    ),
                  ),
                ],
              ),
            ],

            if (controller.errorMessage case final message?) ...<Widget>[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colorScheme.error.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  message,
                  style: TextStyle(color: colorScheme.error, fontSize: 13),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The hero of the app: a dark pressure-mat panel showing the live foot map
/// while recording, or the peak-pressure map of the last session otherwise.
class _HeroMat extends StatelessWidget {
  const _HeroMat({
    required this.controller,
    required this.latest,
    required this.onOpenLiveSession,
  });

  final SessionController controller;
  final WalkingSession? latest;
  final Future<void> Function() onOpenLiveSession;

  @override
  Widget build(BuildContext context) {
    final live = controller.hasActiveSession;
    final zones = SensorZone.values;

    final List<double> loads;
    if (live) {
      loads =
          controller.currentFrame?.loads ??
          List<double>.filled(zones.length, 0);
    } else if (latest != null) {
      loads = zones
          .map((z) => latest!.metrics.maximumByZone[z] ?? 0.0)
          .toList(growable: false);
    } else {
      loads = List<double>.filled(zones.length, 0);
    }
    final peak = loads.fold<double>(0, (a, b) => a > b ? a : b);

    return PressureMatPanel(
      child: Builder(
        builder: (context) {
          // Inside the panel the dark theme applies.
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final mat = context.semanticColors;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: live
                          ? mat.successColor.withValues(alpha: 0.18)
                          : scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      live ? Icons.directions_walk : Icons.sensors,
                      size: 22,
                      color: live ? mat.successColor : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          live ? 'Session in progress' : 'Simulator connected',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          live
                              ? 'Duration: ${formatDuration(controller.activeDuration)}'
                              : '50 samples/sec • Ready',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mat.matMutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          live
                              ? 'Peak right now'
                              : latest != null
                              ? 'Peak in last session'
                              : 'No pressure data yet',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: mat.matMutedText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            peak > 0 ? formatPressure(peak) : '—',
                            style: theme.textTheme.displayMedium?.copyWith(
                              color: mat.matText,
                              fontSize: 40,
                              height: 1.05,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          peak > 0
                              ? pressureBand(peak)
                              : 'Start a session to see your map',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mat.matMutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(height: 230, child: FootPressureMap(loads: loads)),
                ],
              ),
              const SizedBox(height: 14),
              const PressureLegend(),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpenLiveSession,
                  icon: Icon(
                    live ? Icons.play_arrow : Icons.play_circle_outline,
                  ),
                  label: Text(
                    live ? 'Return to active session' : 'Start walking session',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SensorStatusBadge extends StatelessWidget {
  const _SensorStatusBadge({required this.hasActive});

  final bool hasActive;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final color = hasActive ? semantic.successColor : const Color(0xFF64748B);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            hasActive ? 'Streaming' : 'Simulated',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatMetricTile extends StatelessWidget {
  const _StatMetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
  });

  final String label;
  final String value;
  final String unit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.panelRadius),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 14, color: colorScheme.primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(height: 1.0),
          ),
          const SizedBox(height: 2),
          Text(
            unit,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalBaselineCard extends StatelessWidget {
  const _PersonalBaselineCard({required this.baseline});

  final PersonalBaseline baseline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.semanticColors;

    final isEstablished = baseline.isEstablished;
    final count = baseline.sessionCount;
    final requiredCount = baseline.requiredSessionCount;
    final meanMetric = baseline.metrics['Mean load index'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  isEstablished
                      ? Icons.verified_outlined
                      : Icons.pending_actions_outlined,
                  size: 20,
                  color: isEstablished
                      ? semantic.successColor
                      : colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEstablished
                        ? 'Personal baseline established'
                        : 'Establishing personal baseline ($count/$requiredCount)',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              isEstablished
                  ? 'Your baseline reference is established from $count simulated sessions (demo kPa scale). Baseline mean pressure: ${meanMetric != null ? formatPressure(meanMetric.mean) : '—'}.'
                  : 'Record at least $requiredCount valid walking sessions to establish your individual reference load profile.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (!isEstablished) ...<Widget>[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (count / requiredCount).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: colorScheme.surfaceContainerHigh,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
