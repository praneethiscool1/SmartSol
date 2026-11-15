import 'package:flutter/material.dart';

import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../services/session_replay_controller.dart';
import '../utils/formatters.dart';
import '../widgets/demo_banner.dart';
import '../widgets/foot_pressure_map.dart';

/// Interactive replay screen for historical walking sessions, playing back
/// recorded frames with microsecond timestamp fidelity across all eight zones.
class SessionReplayScreen extends StatefulWidget {
  const SessionReplayScreen({
    super.key,
    required this.session,
  });

  final WalkingSession session;

  @override
  State<SessionReplayScreen> createState() => _SessionReplayScreenState();
}

class _SessionReplayScreenState extends State<SessionReplayScreen> {
  late final SessionReplayController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SessionReplayController(frames: widget.session.frames);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatReplayTime(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final millis =
        (duration.inMilliseconds.remainder(1000) ~/ 10).toString().padLeft(2, '0');
    return '$minutes:$seconds.$millis';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final session = widget.session;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Replay'),
        actions: <Widget>[
          if (_controller.hasFrames)
            PopupMenuButton<double>(
              initialValue: _controller.playbackSpeed,
              tooltip: 'Playback speed',
              icon: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '${_controller.playbackSpeed}x',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 18),
                ],
              ),
              onSelected: _controller.setPlaybackSpeed,
              itemBuilder: (context) => const <PopupMenuEntry<double>>[
                PopupMenuItem<double>(
                  value: 0.5,
                  child: Text('0.5x Speed (Slow)'),
                ),
                PopupMenuItem<double>(
                  value: 1.0,
                  child: Text('1.0x Speed (Realtime)'),
                ),
                PopupMenuItem<double>(
                  value: 2.0,
                  child: Text('2.0x Speed (Fast)'),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: _controller.frames.isEmpty
            ? _buildEmptyState(context)
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const DemoBanner(compact: true),
                    const SizedBox(height: 12),

                    // Header Info
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                formatSessionDate(session.startedAt),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${session.frames.length} frames • ${formatDuration(session.activeDuration)} active duration',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Plantar visualization card
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: colorScheme.outlineVariant
                                .withValues(alpha: 0.6),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: <Widget>[
                              // Foot Silhouette with Instantaneous Heatmap & CoL
                              Center(
                                child: SizedBox(
                                  height: 210,
                                  child: FootPressureMap(
                                    loads: _controller.currentFrame?.loads,
                                    instantaneousCol: _controller.currentCol,
                                    showTrajectory: false,
                                    showHeatmap: true,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Instantaneous CoL / Swing status badge
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: _controller.currentCol != null
                                            ? const Color(0xFF2563EB)
                                            : colorScheme.outline,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _controller.currentCol != null
                                            ? 'Est. CoL: (${_controller.currentCol!.x.toStringAsFixed(1)}, ${_controller.currentCol!.y.toStringAsFixed(1)}) • Load: ${_controller.currentCol!.totalLoad.toStringAsFixed(0)}'
                                            : 'Swing phase / Low load (CoL undefined)',
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style:
                                            theme.textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontFamily:
                                              _controller.currentCol != null
                                                  ? 'monospace'
                                                  : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),

                              // 8-Zone Instantaneous Load Values Grid
                              _buildZoneGrid(
                                context,
                                _controller.currentFrame?.loads,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Timeline Scrubber & Frame Info Card
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: colorScheme.outlineVariant
                                .withValues(alpha: 0.6),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                          child: Column(
                            children: <Widget>[
                              // Time display row
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    _formatReplayTime(
                                      _controller.currentElapsedDuration,
                                    ),
                                    style:
                                        theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Text(
                                        'Frame ${_controller.currentIndex + 1} of ${_controller.totalFrames}',
                                        textAlign: TextAlign.center,
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _formatReplayTime(_controller.totalDuration),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),

                              // Timeline Slider
                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 7,
                                  ),
                                ),
                                child: Slider(
                                  value: _controller.progress,
                                  onChanged: _controller.seekToProgress,
                                ),
                              ),

                              // Playback transport controls row
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                children: <Widget>[
                                  IconButton(
                                    icon: const Icon(Icons.replay),
                                    tooltip: 'Reset to beginning',
                                    onPressed: _controller.reset,
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.skip_previous),
                                    tooltip: 'Previous frame',
                                    onPressed: _controller.stepBackward,
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      shape: const CircleBorder(),
                                      padding: const EdgeInsets.all(14),
                                    ),
                                    onPressed: _controller.togglePlayPause,
                                    child: Icon(
                                      _controller.isPlaying
                                          ? Icons.pause
                                          : Icons.play_arrow,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.skip_next),
                                    tooltip: 'Next frame',
                                    onPressed: _controller.stepForward,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Playback speed selector row
                              Center(
                                child: SegmentedButton<double>(
                                  style: ButtonStyle(
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    textStyle: WidgetStateProperty.all(
                                      theme.textTheme.labelSmall
                                          ?.copyWith(fontSize: 10),
                                    ),
                                  ),
                                  segments: const <ButtonSegment<double>>[
                                    ButtonSegment<double>(
                                      value: 0.5,
                                      label: Text('0.5x'),
                                    ),
                                    ButtonSegment<double>(
                                      value: 1.0,
                                      label: Text('1x'),
                                    ),
                                    ButtonSegment<double>(
                                      value: 2.0,
                                      label: Text('2x'),
                                    ),
                                  ],
                                  selected: <double>{
                                    _controller.playbackSpeed,
                                  },
                                  onSelectionChanged: (set) =>
                                      _controller.setPlaybackSpeed(set.first),
                                ),
                              ),

                              // End of session indicator
                              if (_controller.isAtEnd) ...<Widget>[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer
                                        .withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Replay reached end of session',
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Disclaimer Notice
                    Text(
                      'Replay of simulated demo data in approximate kPa (full scale = 400 kPa). Not calibrated physical pressure or clinical assessment.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.replay_outlined,
              size: 48,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No frames recorded',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'This walking session contains no recorded sensor frames to replay.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildZoneGrid(BuildContext context, List<double>? loads) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final zones = SensorZone.values;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: zones.map((zone) {
        final loadVal = (loads != null && zone.index < loads.length)
            ? loads[zone.index]
            : 0.0;
        return Container(
          width: 72,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            children: <Widget>[
              Text(
                zone.shortLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                loadVal.toStringAsFixed(1),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        );
      }).toList(growable: false),
    );
  }
}
