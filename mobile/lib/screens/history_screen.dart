import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/walking_session.dart';
import '../services/personal_baseline_service.dart';
import '../utils/formatters.dart';
import '../utils/pressure_units.dart';
import '../widgets/demo_banner.dart';
import 'session_comparison_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.controller,
    required this.onOpenSession,
  });

  final SessionController controller;
  final Future<void> Function(WalkingSession session) onOpenSession;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final Set<int> _comparisonIds = <int>{};

  void _toggleComparison(int id) {
    setState(() {
      if (_comparisonIds.contains(id)) {
        _comparisonIds.remove(id);
      } else if (_comparisonIds.length < 2) {
        _comparisonIds.add(id);
      }
    });
  }

  Future<void> _showComparison() async {
    final selected = widget.controller.history
        .where(
          (session) =>
              session.id != null && _comparisonIds.contains(session.id),
        )
        .toList(growable: false);
    if (selected.length != 2) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SessionComparisonScreen(
          sessionA: selected[0],
          sessionB: selected[1],
          history: widget.controller.history,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, child) {
        final sessions = widget.controller.history;
        return RefreshIndicator(
          onRefresh: widget.controller.refreshHistory,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: <Widget>[
              const DemoBanner(compact: true),
              const SizedBox(height: 14),

              // Historical Consistency Overview
              if (sessions.isNotEmpty) ...<Widget>[
                _HistoricalOverviewCard(sessions: sessions),
                const SizedBox(height: 14),
              ],

              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Saved sessions',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (_comparisonIds.length == 2)
                    FilledButton.tonalIcon(
                      onPressed: _showComparison,
                      icon: const Icon(Icons.compare_arrows),
                      label: const Text('Compare'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _comparisonIds.isEmpty
                    ? 'Tap a session to open it, or use the check boxes to compare two demos.'
                    : '${_comparisonIds.length} of 2 selected for comparison.',
              ),
              const SizedBox(height: 12),
              if (sessions.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: <Widget>[
                        Icon(Icons.history_toggle_off, size: 42),
                        SizedBox(height: 12),
                        Text('No local sessions yet.'),
                        SizedBox(height: 4),
                        Text(
                          'Complete a simulated walking session to build your offline history.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...sessions.map((session) => _sessionTile(context, session)),
              if (widget.controller.errorMessage
                  case final message?) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _sessionTile(BuildContext context, WalkingSession session) {
    final id = session.id!;
    return Dismissible(
      key: ValueKey<int>(id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.error,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          Icons.delete_outline,
          color: Theme.of(context).colorScheme.onError,
        ),
      ),
      confirmDismiss: (_) async {
        return showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete session?'),
            content: const Text(
              'This removes the saved local demo session and its recorded frames.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) {
        widget.controller.deleteSession(id);
        _comparisonIds.remove(id);
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          leading: Checkbox(
            value: _comparisonIds.contains(id),
            onChanged: (_) => _toggleComparison(id),
          ),
          title: Text(
            formatSessionDate(session.startedAt),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${formatDuration(session.activeDuration)} • ${session.metrics.estimatedSteps} demo steps • peak ${formatPressure(session.metrics.peakLoad)}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async => widget.onOpenSession(session),
        ),
      ),
    );
  }
}

class _HistoricalOverviewCard extends StatelessWidget {
  const _HistoricalOverviewCard({required this.sessions});

  final List<WalkingSession> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final totalDurationMs = sessions.fold<int>(
      0,
      (sum, s) => sum + s.activeDuration.inMilliseconds,
    );
    final totalDuration = Duration(milliseconds: totalDurationMs);

    final cadences = sessions
        .map((s) => s.metrics.cadenceStepsPerMinute)
        .whereType<double>()
        .toList(growable: false);
    final avgCadence = cadences.isNotEmpty
        ? cadences.reduce((a, b) => a + b) / cadences.length
        : null;

    final avgLoad = sessions.isNotEmpty
        ? sessions.map((s) => s.metrics.meanLoad).reduce((a, b) => a + b) /
              sessions.length
        : 0.0;

    final isSim = sessions.isEmpty || sessions.last.isSimulated;
    final baseline = const PersonalBaselineService().build(
      sessions,
      isSimulated: isSim,
    );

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.analytics_outlined,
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
                        'Historical consistency overview',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${sessions.length} total recorded session${sessions.length == 1 ? "" : "s"}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: baseline.isEstablished
                        ? colorScheme.primaryContainer
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        baseline.isEstablished
                            ? Icons.verified_user_outlined
                            : Icons.hourglass_top_outlined,
                        size: 13,
                        color: baseline.isEstablished
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        baseline.isEstablished
                            ? 'Baseline set'
                            : '${baseline.sessionCount}/5 baseline',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: baseline.isEstablished
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 3-Metric Summary Row
            Row(
              children: <Widget>[
                Expanded(
                  child: _metricTile(
                    context,
                    label: 'Total time',
                    value: formatDuration(totalDuration),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _metricTile(
                    context,
                    label: 'Avg cadence',
                    value: avgCadence != null
                        ? '${avgCadence.toStringAsFixed(0)} spm'
                        : 'Unavailable',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _metricTile(
                    context,
                    label: 'Historical mean',
                    value: formatPressure(avgLoad),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricTile(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 10,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              fontSize: 11.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
