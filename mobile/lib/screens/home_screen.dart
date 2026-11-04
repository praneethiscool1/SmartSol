import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/walking_session.dart';
import '../utils/formatters.dart';
import '../widgets/demo_banner.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenLiveSession,
    required this.onOpenSession,
  });

  final SessionController controller;
  final Future<void> Function() onOpenLiveSession;
  final Future<void> Function(WalkingSession session) onOpenSession;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final sessions = controller.history.take(3).toList();
        final latest = sessions.isEmpty ? null : sessions.first;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: <Widget>[
            const DemoBanner(),
            const SizedBox(height: 20),
            Text(
              'Walk with confidence.',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Explore a simulated eight-zone insole while SmartSol stores each completed demo locally.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.bluetooth_disabled,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Simulator connected',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const _StatusPill(label: 'Demo mode'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Physical ESP32/BLE hardware is not required for this session.',
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onOpenLiveSession,
                        icon: Icon(
                          controller.hasActiveSession
                              ? Icons.play_arrow
                              : Icons.directions_walk,
                        ),
                        label: Text(
                          controller.hasActiveSession
                              ? 'Return to active session'
                              : 'Start walking session',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Recent trend',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: latest == null
                    ? const Text(
                        'No completed demo sessions yet. Start a session to create your first local trend entry.',
                      )
                    : Row(
                        children: <Widget>[
                          const Icon(
                            Icons.show_chart,
                            size: 32,
                            color: Color(0xFF126A6B),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Latest average load',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(
                                  '${latest.metrics.meanLoad.toStringAsFixed(1)} / 100',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                          Text('${latest.metrics.estimatedSteps} demo steps'),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Previous sessions',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (sessions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'Saved sessions will appear here after you stop a recording.',
                  ),
                ),
              )
            else
              ...sessions.map(
                (session) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.directions_walk),
                    ),
                    title: Text(formatSessionDate(session.startedAt)),
                    subtitle: Text(
                      '${formatDuration(session.activeDuration)} • ${session.metrics.estimatedSteps} demo steps',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => onOpenSession(session),
                  ),
                ),
              ),
            if (controller.errorMessage case final message?) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F3F1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF0B6460),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
