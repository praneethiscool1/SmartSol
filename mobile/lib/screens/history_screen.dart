import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/walking_session.dart';
import '../utils/formatters.dart';
import '../widgets/demo_banner.dart';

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
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Demo session comparison'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _ComparisonRow(
              label: 'Active duration',
              left: formatDuration(selected[0].activeDuration),
              right: formatDuration(selected[1].activeDuration),
            ),
            _ComparisonRow(
              label: 'Estimated steps',
              left: '${selected[0].metrics.estimatedSteps}',
              right: '${selected[1].metrics.estimatedSteps}',
            ),
            _ComparisonRow(
              label: 'Mean load',
              left: formatLoad(selected[0].metrics.meanLoad),
              right: formatLoad(selected[1].metrics.meanLoad),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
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
              const SizedBox(height: 18),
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
          borderRadius: BorderRadius.circular(20),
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
            '${formatDuration(session.activeDuration)} • ${session.metrics.estimatedSteps} demo steps • avg ${session.metrics.meanLoad.toStringAsFixed(1)}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async => widget.onOpenSession(session),
        ),
      ),
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.left,
    required this.right,
  });

  final String label;
  final String left;
  final String right;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label)),
          SizedBox(
            width: 72,
            child: Text(
              left,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: Text(
              right,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
