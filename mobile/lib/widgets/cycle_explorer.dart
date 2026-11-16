import 'package:flutter/material.dart';

import '../models/gait_analysis.dart';
import '../utils/pressure_units.dart';

/// Links stored cycle evidence directly to the original recording.
class CycleExplorer extends StatefulWidget {
  const CycleExplorer({super.key, required this.cycles, required this.onSeek});
  final List<DetectedGaitCycle> cycles;
  final ValueChanged<Duration> onSeek;

  @override
  State<CycleExplorer> createState() => _CycleExplorerState();
}

class _CycleExplorerState extends State<CycleExplorer> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final cycles = widget.cycles;
    final selected = _selected.clamp(0, cycles.isEmpty ? 0 : cycles.length - 1);
    final cycle = cycles.isEmpty ? null : cycles[selected];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Explore detected cycles',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Jump to the recorded evidence. Events are algorithm estimates from one insole, not clinically verified gait phases.',
            ),
            if (cycle == null)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'No detected cycles are available for this recording.',
                ),
              )
            else ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous cycle',
                    onPressed: selected > 0
                        ? () => setState(() => _selected = selected - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      'Cycle ${selected + 1} of ${cycles.length}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next cycle',
                    onPressed: selected + 1 < cycles.length
                        ? () => setState(() => _selected = selected + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Text(
                'Detected contact: ${cycle.estimatedStanceDurationMs} ms · Peak mean load: ${formatPressure(cycle.peakLoadIndex)}',
              ),
              if (!cycle.isValid)
                const Text(
                  'Inconsistent event timing; navigation is unavailable.',
                )
              else
                Wrap(
                  spacing: 8,
                  children: [
                    for (final event in <String, int>{
                      'Start': cycle.startOffsetMs,
                      'Peak': cycle.peakOffsetMs,
                      'End': cycle.endOffsetMs,
                    }.entries)
                      OutlinedButton(
                        onPressed: () =>
                            widget.onSeek(Duration(milliseconds: event.value)),
                        child: Text(event.key),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
