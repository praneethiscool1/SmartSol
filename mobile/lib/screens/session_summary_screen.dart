import 'dart:io';

import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../services/backend_gateway.dart';
import '../services/personal_baseline_service.dart';
import '../services/session_export_service.dart';
import '../theme/app_theme.dart';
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
  final _exportService = const SessionExportService();
  bool _exporting = false;

  void _showFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : null,
      ),
    );
  }

  Future<void> _shareCsv() async {
    setState(() => _exporting = true);
    try {
      final file = await _exportService.exportAndShareCsv(widget.session);
      final fileName = file.path.split(Platform.pathSeparator).last;
      _showFeedback('Share sheet opened: $fileName');
    } catch (e) {
      _showFeedback('Share failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _saveCsv() async {
    setState(() => _exporting = true);
    try {
      final result = await _exportService.exportAndSaveCsv(widget.session);
      if (result.isSaved) {
        final fileName = _exportService.generateFileName(
          widget.session,
          ExportFormat.csv,
        );
        _showFeedback('File saved to device: $fileName');
      } else if (result.isCancelled) {
        _showFeedback('Save cancelled');
      } else {
        _showFeedback(
          'Save failed: ${result.errorMessage ?? 'Unknown error'}',
          isError: true,
        );
      }
    } catch (e) {
      _showFeedback('Save failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _shareJson() async {
    setState(() => _exporting = true);
    try {
      final prior = widget.controller.history.where(
        (s) => s.id != widget.session.id,
      );
      final baseline = const PersonalBaselineService().compareMeanLoad(
        widget.session,
        prior,
      );
      final file = await _exportService.exportAndShareJson(
        widget.session,
        baselineComparison: baseline,
      );
      final fileName = file.path.split(Platform.pathSeparator).last;
      _showFeedback('Share sheet opened: $fileName');
    } catch (e) {
      _showFeedback('Share failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _saveJson() async {
    setState(() => _exporting = true);
    try {
      final prior = widget.controller.history.where(
        (s) => s.id != widget.session.id,
      );
      final baseline = const PersonalBaselineService().compareMeanLoad(
        widget.session,
        prior,
      );
      final result = await _exportService.exportAndSaveJson(
        widget.session,
        baselineComparison: baseline,
      );
      if (result.isSaved) {
        final fileName = _exportService.generateFileName(
          widget.session,
          ExportFormat.json,
        );
        _showFeedback('File saved to device: $fileName');
      } else if (result.isCancelled) {
        _showFeedback('Save cancelled');
      } else {
        _showFeedback(
          'Save failed: ${result.errorMessage ?? 'Unknown error'}',
          isError: true,
        );
      }
    } catch (e) {
      _showFeedback('Save failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _showExportSheet() async {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Export Session Data',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose a format to share via Android share sheet or save directly to Downloads or your device.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),

              // CARD 1: CSV FORMAT
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.table_chart_outlined,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'CSV Format (Spreadsheet & raw loads)',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Includes timestamps, sequence numbers, all 8 sensor zone load indices, and quality flags with disclaimer preserved.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.share_outlined, size: 16),
                            label: const Text('Share CSV'),
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _shareCsv();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            icon: const Icon(Icons.download_outlined, size: 16),
                            label: const Text('Save to device'),
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _saveCsv();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // CARD 2: JSON FORMAT
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.data_object_outlined,
                            size: 18,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'JSON Format (Full analysis & metrics)',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Complete structured object including summary metrics, gait cycle analysis, baseline comparisons, and raw frame arrays.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.share_outlined, size: 16),
                            label: const Text('Share JSON'),
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _shareJson();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            icon: const Icon(Icons.download_outlined, size: 16),
                            label: const Text('Save to device'),
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _saveJson();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final metrics = session.metrics;
    final insights = widget.controller.insightsFor(session);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Session summary'),
        actions: <Widget>[
          if (_exporting)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Export session',
              onPressed: _showExportSheet,
            ),
        ],
      ),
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
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),

            // Actions row: AI Report & Export
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('AI report'),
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
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('Export data'),
                    onPressed: _showExportSheet,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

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
                _MetricCard(
                  label: 'Acquisition rate',
                  value: session.observedFrequencyHz != null
                      ? '${session.observedFrequencyHz!.toStringAsFixed(1)} Hz'
                      : '50.0 Hz target',
                  subtitle: '50.0 Hz target',
                  icon: Icons.graphic_eq_outlined,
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
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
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
                        title: Text(zone.label),
                        subtitle: Text(
                          'Min: ${formatLoad(metrics.minimumByZone[zone] ?? 0)} • Max: ${formatLoad(metrics.maximumByZone[zone] ?? 0)}',
                        ),
                        trailing: Text(
                          formatLoad(metrics.averageByZone[zone] ?? 0),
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
                color: insight.caution
                    ? context.semanticColors.warningBackground
                    : null,
                shape: insight.caution
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: context.semanticColors.warningBorder,
                        ),
                      )
                    : null,
                child: ListTile(
                  leading: Icon(
                    insight.caution
                        ? Icons.info_outline
                        : Icons.auto_awesome_outlined,
                    color: insight.caution
                        ? context.semanticColors.warningText
                        : Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    insight.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: insight.caution
                          ? context.semanticColors.warningText
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    insight.message,
                    style: TextStyle(
                      color: insight.caution
                          ? context.semanticColors.warningText
                              .withValues(alpha: 0.9)
                          : null,
                    ),
                  ),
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
    this.subtitle,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;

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
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
