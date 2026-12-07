import 'dart:io';

import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../services/backend_gateway.dart';
import '../services/centre_of_load_service.dart';
import '../services/personal_baseline_service.dart';
import '../services/demo_sensor_data_source.dart';
import '../services/session_export_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pressure_units.dart';
import '../widgets/baseline_summary_card.dart';
import '../widgets/demo_banner.dart';
import '../widgets/foot_pressure_map.dart';
import '../widgets/gait_phase_card.dart';
import '../widgets/pressure_legend.dart';
import '../widgets/pressure_mat_panel.dart';
import '../widgets/session_chart.dart';
import '../widgets/zone_distribution_card.dart';
import 'ai_report_screen.dart';
import 'session_comparison_screen.dart';
import 'session_replay_screen.dart';

enum PlantarDisplayMode { heatmap, trajectory }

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

  PlantarDisplayMode _plantarMode = PlantarDisplayMode.heatmap;

  // Cached aggregates calculated once to avoid per-rebuild computation
  late List<double> _averageLoads;
  late List<CentreOfLoadPoint> _colTrajectory;

  @override
  void initState() {
    super.initState();
    _computeAggregates();
  }

  @override
  void didUpdateWidget(covariant SessionSummaryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      _computeAggregates();
    }
  }

  void _computeAggregates() {
    final session = widget.session;
    // Use each zone's peak so short loading events are visible on the map.
    _averageLoads = SensorZone.values
        .map((z) => (session.metrics.maximumByZone[z] ?? 0.0).clamp(0.0, 100.0))
        .toList(growable: false);

    const colService = CentreOfLoadService();
    final cycles = session.metrics.gaitAnalysis.cycles;
    _colTrajectory =
        colService.computeAveragedCycleTrajectory(
          frames: session.frames,
          cycles: cycles,
        ) ??
        colService.computeTrajectory(session.frames).points;
  }

  /// Peak load (as load index) for each foot region, highest first.
  Map<String, double> _regionalPeaks(Map<SensorZone, double> peaks) {
    double peakOf(List<SensorZone> zones) => zones
        .map((z) => peaks[z] ?? 0.0)
        .fold<double>(0.0, (a, b) => a > b ? a : b);
    final regions = <String, double>{
      'Rearfoot (heel)': peakOf(const <SensorZone>[
        SensorZone.heelMedial,
        SensorZone.heelLateral,
      ]),
      'Midfoot': peakOf(const <SensorZone>[SensorZone.midfootLateral]),
      'Forefoot (ball)': peakOf(const <SensorZone>[
        SensorZone.mth1,
        SensorZone.mth2_3,
        SensorZone.mth5,
      ]),
      'Toes': peakOf(const <SensorZone>[SensorZone.bigToe, SensorZone.toes2_4]),
    };
    return regions;
  }

  void _showFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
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

  bool get _isExample =>
      widget.session.context['scenario'] == exampleScenarioKey;

  Future<void> _showComparePicker() async {
    if (_isExample) {
      final other = await buildExampleSession(alternate: true);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SessionComparisonScreen(
            sessionA: widget.session,
            sessionB: other,
            history: const <WalkingSession>[],
          ),
        ),
      );
      return;
    }
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final otherSessions = widget.controller.history
        .where((s) => s.id != null && s.id != widget.session.id)
        .toList(growable: false);

    if (otherSessions.isEmpty) {
      _showFeedback('No other recorded sessions available to compare.');
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Select session to compare',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(sheetContext),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Comparing with Session ${widget.session.id ?? 1} (${formatSessionDate(widget.session.startedAt)}).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: otherSessions.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final other = otherSessions[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.directions_walk,
                            size: 18,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                        title: Text(
                          'Session ${other.id ?? (index + 1)} • ${formatSessionDate(other.startedAt)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${formatDuration(other.activeDuration)} • ${other.metrics.estimatedSteps} steps • peak ${formatPressure(other.metrics.peakLoad)}',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                        trailing: const Icon(Icons.compare_arrows),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => SessionComparisonScreen(
                                sessionA: widget.session,
                                sessionB: other,
                                history: widget.controller.history,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final metrics = session.metrics;
    final insights = widget.controller.insightsFor(session);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
          else ...<Widget>[
            IconButton(
              icon: const Icon(Icons.compare_arrows),
              tooltip: 'Compare session',
              onPressed: _showComparePicker,
            ),
            IconButton(
              icon: const Icon(Icons.play_circle_outline),
              tooltip: 'Replay session',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => SessionReplayScreen(session: session),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Export session',
              onPressed: _showExportSheet,
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: <Widget>[
            if (session.isSimulated) const DemoBanner(compact: true),
            const SizedBox(height: 18),
            Text(
              _isExample
                  ? 'Example walking report'
                  : formatSessionDate(session.startedAt),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Completed locally • ${formatDuration(session.activeDuration)} active duration',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),

            // Actions: Replay Session, Compare, AI Report & Export
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.play_circle_outline, size: 20),
                label: const Text('Replay session recording'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => SessionReplayScreen(session: session),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.compare_arrows, size: 18),
                    label: const Text('Compare session'),
                    onPressed: _showComparePicker,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.summarize_outlined, size: 18),
                    label: const Text('Walking report'),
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
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Export data'),
                onPressed: _showExportSheet,
              ),
            ),
            const SizedBox(height: 18),

            // Top Quick Summary Metric Cards
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _MetricCard(
                  label: session.isSimulated
                      ? 'Simulated peak pressure'
                      : 'Peak load',
                  value: formatSessionPressure(
                    metrics.peakLoad,
                    isSimulated: session.isSimulated,
                  ),
                  subtitle: session.isSimulated ? 'Demo scale' : 'Uncalibrated',
                  icon: Icons.compress,
                ),
                _MetricCard(
                  label: 'Estimated steps',
                  value: '${metrics.estimatedSteps}',
                  subtitle: 'Both feet estimated',
                  icon: Icons.directions_walk,
                ),
                _MetricCard(
                  label: 'Cadence',
                  value: metrics.cadenceStepsPerMinute == null
                      ? '—'
                      : '${metrics.cadenceStepsPerMinute!.toStringAsFixed(0)} spm',
                  subtitle: 'Both feet estimated',
                  icon: Icons.speed,
                ),
                _MetricCard(
                  label: 'Active time',
                  value: formatDuration(session.activeDuration),
                  icon: Icons.timer_outlined,
                ),
              ],
            ),
            const SizedBox(height: 22),

            // ─── 1. PLANTAR LOAD & CENTRE-OF-LOAD VISUALIZATION ─────────
            Text(
              'Plantar Load & CoL Tracking',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Card(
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _plantarMode == PlantarDisplayMode.heatmap
                              ? 'Foot load map'
                              : 'Estimated load path',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _plantarMode == PlantarDisplayMode.heatmap
                              ? (session.isSimulated
                                    ? 'Simulated peak pressure by zone (kPa)'
                                    : 'Peak load index by zone')
                              : 'Stance progression trajectory',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<PlantarDisplayMode>(
                            style: ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: WidgetStateProperty.all(
                                theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            segments: const <ButtonSegment<PlantarDisplayMode>>[
                              ButtonSegment<PlantarDisplayMode>(
                                value: PlantarDisplayMode.heatmap,
                                label: Text('Heatmap'),
                                icon: Icon(Icons.grain_outlined, size: 14),
                              ),
                              ButtonSegment<PlantarDisplayMode>(
                                value: PlantarDisplayMode.trajectory,
                                label: Text('Trajectory'),
                                icon: Icon(Icons.alt_route_outlined, size: 14),
                              ),
                            ],
                            selected: <PlantarDisplayMode>{_plantarMode},
                            onSelectionChanged: (selection) {
                              setState(() => _plantarMode = selection.first);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Plantar visualization
                    PressureMatPanel(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: SizedBox(
                          height: 250,
                          child: FootPressureMap(
                            loads: _averageLoads,
                            colTrajectory: _colTrajectory,
                            showTrajectory:
                                _plantarMode == PlantarDisplayMode.trajectory,
                            showHeatmap: true,
                            showValues: session.isSimulated,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Legend when trajectory mode is active
                    if (_plantarMode ==
                        PlantarDisplayMode.trajectory) ...<Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: colorScheme.outlineVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceAround,
                          spacing: 12,
                          runSpacing: 6,
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF16A34A),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Heel contact (Start)',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 14,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0D9488),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Centroid path',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFEA580C),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Toe-off (End)',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Estimated from the eight sensor zones. Demonstrates simulated stance progression; not a clinically validated laboratory Centre of Pressure.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ] else ...<Widget>[
                      Text(
                        session.isSimulated
                            ? 'Numbers show approximate simulated peak pressure. Colours show relative load.'
                            : 'Colours show relative load on a 0-100 scale.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      PressureLegend(isSimulated: session.isSimulated),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ─── 2. EIGHT-ZONE LOADING DISTRIBUTION CARD ───────────────
            ZoneDistributionCard(
              averageByZone: metrics.maximumByZone,
              isSimulated: session.isSimulated,
            ),
            const SizedBox(height: 20),

            // ─── 3. GAIT PHASE BREAKDOWN CARD ──────────────────────────
            GaitPhaseCard(gaitAnalysis: metrics.gaitAnalysis),
            const SizedBox(height: 20),

            // ─── 4. PERSONAL BASELINE COMPARISON CARD ──────────────────
            BaselineSummaryCard(
              session: session,
              history: widget.controller.history,
            ),
            const SizedBox(height: 20),

            // ─── 5. RECORDED SIGNAL TIME SERIES ────────────────────────
            Text(
              'Recorded signal',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Card(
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
                    DropdownButtonFormField<SensorZone>(
                      initialValue: _selectedZone,
                      isExpanded: true,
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
                    const SizedBox(height: 6),
                    Text(
                      session.isSimulated
                          ? 'Simulated pressure over time (kPa).'
                          : 'Load index over time (0-100).',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ─── 6. REGIONAL LOAD INDICES ──────────────────────────────
            Text(
              'Peak load by region',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                children: _regionalPeaks(metrics.maximumByZone).entries
                    .map(
                      (entry) => ListTile(
                        title: Text(entry.key),
                        trailing: Text(
                          formatSessionPressure(
                            entry.value,
                            isSimulated: session.isSimulated,
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 20),

            // ─── 7. SMARTSOL INSIGHTS ──────────────────────────────────
            Text(
              'SmartSol Insights',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            ...insights.map(
              (insight) => Card(
                elevation: 0,
                color: insight.caution
                    ? context.semanticColors.warningBackground
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: insight.caution
                        ? context.semanticColors.warningBorder
                        : colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: ListTile(
                  leading: Icon(
                    insight.caution
                        ? Icons.info_outline
                        : Icons.auto_awesome_outlined,
                    color: insight.caution
                        ? context.semanticColors.warningText
                        : colorScheme.primary,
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
                          ? context.semanticColors.warningText.withValues(
                              alpha: 0.9,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ─── 8. CONSOLIDATED DATA LIMITATIONS ───────────────────────
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              color: colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.verified_outlined,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Data Notice & Engineering Scope',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _LimitationItem(
                      icon: Icons.speed_outlined,
                      text: 'Pressure is shown in kPa using a demo scale (100 index points = 400 kPa). No physical calibration exists yet, so values are approximate. Simulated recordings are demonstrations, not sensor measurements.',
                    ),
                    const SizedBox(height: 6),
                    _LimitationItem(
                      icon: Icons.alt_route_outlined,
                      text: 'Estimated Centre of Load (CoL) and gait phases are single-insole engineering models; not laboratory force-plate or optical motion-capture measurements.',
                    ),
                    const SizedBox(height: 6),
                    _LimitationItem(
                      icon: Icons.person_outline,
                      text: 'Personal baseline is an individual within-person reference from simulated sessions; not a normative population range or clinical diagnosis.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LimitationItem extends StatelessWidget {
  const _LimitationItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 14, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ),
      ],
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
    // Two equal columns that fill the page width (20 px page padding on each
    // side and a 10 px gap) instead of a fixed 160 px that left a blank strip
    // on wider phones.
    final cardWidth = ((MediaQuery.sizeOf(context).width - 40 - 10) / 2)
        .floorToDouble();
    return SizedBox(
      width: cardWidth,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant
                .withValues(alpha: 0.6),
          ),
        ),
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
