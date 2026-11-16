import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../services/demo_sensor_data_source.dart';

class RecordingSetupScreen extends StatefulWidget {
  const RecordingSetupScreen({super.key, required this.controller});
  final SessionController controller;
  @override
  State<RecordingSetupScreen> createState() => _RecordingSetupScreenState();
}

class _RecordingSetupScreenState extends State<RecordingSetupScreen> {
  DemoScenario _scenario = DemoScenario.steady;
  String _footwear = 'Not specified';
  String _surface = 'Not specified';
  bool _busy = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Prepare a recording')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Explore before hardware',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        const Text(
          'All scenarios generate synthetic data. You do not need to walk. No physical insole is connected.',
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<DemoScenario>(
          initialValue: _scenario,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Demonstration scenario',
          ),
          items: [
            for (final scenario in DemoScenario.values)
              DropdownMenuItem(value: scenario, child: Text(scenario.label)),
          ],
          onChanged: _busy ? null : (v) => setState(() => _scenario = v!),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(_scenario.description),
        ),
        DropdownButtonFormField<String>(
          initialValue: _footwear,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Footwear context (optional)',
          ),
          items: [
            for (final value in [
              'Not specified',
              'Shoes A',
              'Shoes B',
              'Barefoot',
            ])
              DropdownMenuItem(value: value, child: Text(value)),
          ],
          onChanged: _busy ? null : (v) => setState(() => _footwear = v!),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _surface,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Surface context (optional)',
          ),
          items: [
            for (final value in [
              'Not specified',
              'Indoor level',
              'Outdoor level',
              'Treadmill',
            ])
              DropdownMenuItem(value: value, child: Text(value)),
          ],
          onChanged: _busy ? null : (v) => setState(() => _surface = v!),
        ),
        const SizedBox(height: 16),
        const Text(
          'For a useful demo, record 20–30 seconds. Keep the app visible; it pauses when backgrounded. Recovery checkpoints are saved every five seconds.',
        ),
        const SizedBox(height: 12),
        const Text(
          'Personal comparisons use the same scenario and context. A baseline needs five valid earlier sessions. Fault scenarios demonstrate limitations rather than health conditions.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  widget.controller.configureDemo(
                    _scenario,
                    footwear: _footwear,
                    surface: _surface,
                  );
                  final started = await widget.controller.start();
                  if (!context.mounted) return;
                  if (started) {
                    Navigator.pop(context, true);
                  } else {
                    setState(() => _busy = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          widget.controller.errorMessage ??
                              'Resolve the recovered recording on Home first.',
                        ),
                      ),
                    );
                  }
                },
          icon: const Icon(Icons.play_arrow),
          label: Text(
            'Begin simulated recording',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: Theme.of(context).colorScheme.onPrimary),
          ),
        ),
      ],
    ),
  );
}
