import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../models/sensor_zone.dart';
import '../services/backend_gateway.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/demo_banner.dart';
import '../widgets/foot_pressure_map.dart';
import '../widgets/pressure_legend.dart';
import '../widgets/pressure_mat_panel.dart';
import '../widgets/sensor_reading_card.dart';
import 'session_summary_screen.dart';

class LiveSessionScreen extends StatefulWidget {
  const LiveSessionScreen({
    super.key,
    required this.controller,
    required this.backend,
  });

  final SessionController controller;
  final BackendGateway backend;

  @override
  State<LiveSessionScreen> createState() => _LiveSessionScreenState();
}

class _LiveSessionScreenState extends State<LiveSessionScreen> {
  var _stopping = false;

  Future<void> _stop() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    final session = await widget.controller.stop();
    if (!mounted) return;
    setState(() => _stopping = false);
    if (session == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The session could not be saved.')),
      );
      return;
    }
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => SessionSummaryScreen(
          controller: widget.controller,
          session: session,
          backend: widget.backend,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, child) {
        final controller = widget.controller;
        final frame = controller.currentFrame;
        final values =
            frame?.loads ?? List<double>.filled(SensorZone.values.length, 0);
        return Scaffold(
          appBar: AppBar(title: const Text('Live plantar load map')),
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final screenHeight = constraints.maxHeight;
                final isCompact = screenHeight < 560;
                final mapHeight = isCompact
                    ? (screenHeight * 0.42).clamp(180.0, 260.0)
                    : (screenHeight < 720 ? 280.0 : 340.0);

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    isCompact ? 4 : 8,
                    20,
                    isCompact ? 16 : 24,
                  ),
                  children: <Widget>[
                    const DemoBanner(compact: true),
                    if (controller.errorMessage != null)
                      Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(controller.errorMessage!),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        controller.phase == SessionPhase.paused
                            ? 'Paused. Resume when ready; backgrounding the app pauses recording.'
                            : controller.rejectedFrames > 0
                            ? '${controller.rejectedFrames} invalid frames rejected. Review quality before comparing.'
                            : values.any((v) => v >= 99.5)
                            ? 'A channel is at the top of its range. This may be a fault scenario.'
                            : controller.activeDuration.inSeconds < 20
                            ? 'Collecting demo data — aim for 20–30 seconds.'
                            : 'Enough duration for a demo. Save to inspect cycle quality.',
                      ),
                    ),
                    SizedBox(height: isCompact ? 10 : 16),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _InfoChip(
                            icon: Icons.timer_outlined,
                            label: 'Session duration',
                            value: formatDuration(controller.activeDuration),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _InfoChip(
                            icon: Icons.sensors_outlined,
                            label: 'Stream status',
                            value: '${controller.phase.name[0].toUpperCase()}${controller.phase.name.substring(1)}',
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isCompact ? 10 : 16),
                    PressureMatPanel(
                      padding: EdgeInsets.zero,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          isCompact ? 14 : 20,
                          isCompact ? 12 : 18,
                          isCompact ? 14 : 20,
                          isCompact ? 10 : 16,
                        ),
                        child: Column(
                          children: <Widget>[
                            SizedBox(
                              height: mapHeight,
                              child: FootPressureMap(frame: frame),
                            ),
                            const SizedBox(height: 8),
                            const PressureLegend(),
                            const SizedBox(height: 6),
                            Text(
                              'Eight measured zones are shown directly; no extra sensor readings are inferred between them.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppSemanticColors.dark.matMutedText,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: isCompact ? 12 : 16),
                    Text(
                      'Sensor readings',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: SensorZone.values.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: isCompact ? 2.6 : 2.25,
                      ),
                      itemBuilder: (context, index) => SensorReadingCard(
                        zone: SensorZone.values[index],
                        value: values[index],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color:
                  Theme.of(context).cardTheme.color ??
                  Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: _SessionControls(
                  phase: controller.phase,
                  stopping: _stopping,
                  onStart: controller.start,
                  onPause: controller.pause,
                  onResume: controller.resume,
                  onStop: _stop,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: Theme.of(context).textTheme.labelSmall),
                Text(
                  value,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionControls extends StatelessWidget {
  const _SessionControls({
    required this.phase,
    required this.stopping,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  final SessionPhase phase;
  final bool stopping;
  final Future<void> Function() onStart;
  final Future<void> Function() onPause;
  final Future<void> Function() onResume;
  final Future<void> Function() onStop;

  @override
  Widget build(BuildContext context) {
    if (phase == SessionPhase.idle) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onStart,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start simulated session'),
        ),
      );
    }
    if (phase == SessionPhase.saving || stopping) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: CircularProgressIndicator(),
        ),
      );
    }
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            onPressed: phase == SessionPhase.recording ? onPause : onResume,
            icon: Icon(
              phase == SessionPhase.recording ? Icons.pause : Icons.play_arrow,
            ),
            label: Text(phase == SessionPhase.recording ? 'Pause' : 'Resume'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: onStop,
            icon: const Icon(Icons.stop),
            label: const Text('Stop & save'),
          ),
        ),
      ],
    );
  }
}
