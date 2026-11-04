import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../services/backend_gateway.dart';
import '../utils/formatters.dart';
import 'ai_report_screen.dart';
import '../widgets/demo_banner.dart';
import '../widgets/session_chart.dart';

class SessionSummaryScreen extends StatefulWidget {
  const SessionSummaryScreen({
    super.key,
    required this.controller,
    required this.session,
    required this.backend,
  });

  final SessionController controller;
  final WalkingSession session;
  final BackendGateway backend;

  @override
  State<SessionSummaryScreen> createState() => _SessionSummaryScreenState();
}

class _SessionSummaryScreenState extends State<SessionSummaryScreen> {
  SensorZone _selectedZone = SensorZone.heelMedial;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final metrics = session.metrics;
    final insights = widget.controller.insightsFor(session);
    return Scaffold(
      appBar: AppBar(title: const Text('Session summary')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: <Widget>[
            const DemoBanner(compact: true),
            const SizedBox(height: 18),
            Text(
              formatSessionDate(session.startedAt),
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Completed locally • ${formatDuration(session.activeDuration)} active duration',
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Open SmartSol AI report'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => AiReportScreen(
                      controller: widget.controller,
                      session: session,
                      backend: widget.backend,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _MetricCard(
                  label: 'Demo steps',
                  value: '${metrics.estimatedSteps}',
                  icon: Icons.directions_walk,
                ),
                _MetricCard(
                  label: 'Estimated cadence',
                  value: metrics.cadenceStepsPerMinute == null
                      ? '—'
                      : '${metrics.cadenceStepsPerMinute!.toStringAsFixed(0)} spm',
                  icon: Icons.speed,
                ),
                _MetricCard(
                  label: 'Frames saved',
                  value: '${metrics.sampleCount}',
                  icon: Icons.save_outlined,
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              'Recorded signal',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    DropdownButtonFormField<SensorZone>(
                      initialValue: _selectedZone,
                      decoration: const InputDecoration(
                        labelText: 'Displayed zone',
                        border: OutlineInputBorder(),
                      ),
                      items: SensorZone.values
                          .map(
                            (zone) => DropdownMenuItem<SensorZone>(
                              value: zone,
                              child: Text(zone.label),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (zone) {
                        if (zone != null) setState(() => _selectedZone = zone);
                      },
                    ),
                    const SizedBox(height: 14),
                    SessionChart(frames: session.frames, zone: _selectedZone),
                    const SizedBox(height: 4),
                    Text(
                      'Normalized load index (0–100), not calibrated pressure.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Regional load indices',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: metrics.regionalLoadIndices.entries
                    .map(
                      (entry) => ListTile(
                        title: Text(entry.key),
                        trailing: Text(
                          formatLoad(entry.value),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Zone statistics',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: SensorZone.values
                    .map(
                      (zone) => ListTile(
                        dense: true,
                        title: Text(zone.label),
                        subtitle: Text(
                          'min ${metrics.minimumByZone[zone]!.toStringAsFixed(1)} • max ${metrics.maximumByZone[zone]!.toStringAsFixed(1)}',
                        ),
                        trailing: Text(
                          metrics.averageByZone[zone]!.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'SmartSol Insights',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...insights.map(
              (insight) => Card(
                color: insight.caution ? const Color(0xFFFFF8E8) : null,
                child: ListTile(
                  leading: Icon(
                    insight.caution
                        ? Icons.info_outline
                        : Icons.auto_awesome_outlined,
                  ),
                  title: Text(
                    insight.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(insight.message),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 14),
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
