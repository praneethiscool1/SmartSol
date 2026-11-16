import 'package:flutter/material.dart';

import '../services/firmware_csv_decoder.dart';

class ReadinessScreen extends StatefulWidget {
  const ReadinessScreen({super.key});
  @override
  State<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends State<ReadinessScreen> {
  String? _result;
  void _runPacketCheck() {
    final decoder = FirmwareCsvDecoder();
    String row(int seq) =>
        '${seq * 20},$seq,100,200,300,400,500,600,700,800,0x00,0x00\n';
    final text = '${row(0)}${row(1)}${row(3)}${row(3)}bad packet\n';
    decoder.addChunk(text.substring(0, 17));
    decoder.addChunk(text.substring(17));
    setState(
      () => _result =
          '${decoder.acceptedPackets} accepted · ${decoder.missingPackets} missing · ${decoder.rejectedLines} rejected. Expected: 3 accepted, 1 missing, 2 rejected. Synthetic packets only; no device was contacted.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Readiness and demo lab')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Software now. Hardware next.',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        const Text(
          'SmartSol is an offline-first engineering prototype. Synthetic recordings exercise the application; they do not establish pressure calibration or clinical validity.',
        ),
        _section(
          context,
          'Ready to demonstrate',
          Icons.check_circle_outline,
          const [
            'Eight-zone simulation, recording and local history',
            'Recovery checkpoints and guided collection',
            'Replay, cycle exploration, comparisons and export',
            'Local insights with optional consented backend reports',
          ],
        ),
        _section(
          context,
          'Waiting for physical hardware',
          Icons.build_outlined,
          const [
            'Confirm board, mux wiring, channel order and safe voltage levels',
            'Validate serial packets with the documented raw ADC contract',
            'Agree BLE services and packet framing, then implement transport',
            'Measure per-sensor response and calibration before physical pressure units',
            'Validate gait timing and recording quality using real reference measurements',
          ],
        ),
        _section(
          context,
          'A five-minute teacher demonstration',
          Icons.school_outlined,
          const [
            '1. Start a steady simulated recording and explain the eight zones.',
            '2. Pause, resume and save; show recording quality and local insights.',
            '3. Open Replay, inspect cycle overlays and jump to a detected peak.',
            '4. Record a different scenario; compare both saved sessions.',
            '5. Export JSON; explain optional backend consent and offline operation.',
            '6. Show this readiness page and distinguish completed software from hardware validation.',
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Packet fault workbench',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Text(
                  'Exercises the current firmware CSV decoder with split chunks, a missing sequence, a duplicate and a malformed line. Raw ADC is kept separate from normalized app values.',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _runPacketCheck,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run local packet check'),
                ),
                if (_result != null) SelectableText(_result!),
              ],
            ),
          ),
        ),
        _section(context, 'What AI means here', Icons.info_outline, const [
          'Local analytics: deterministic calculations from the recording.',
          'Personal comparison: statistics from at least five comparable valid prior sessions.',
          'Gemini: optional explanation of a simulated summary; no raw recordings are uploaded.',
          'Custom ML model: not trained. Real consented datasets and participant-wise evaluation are still needed.',
        ]),
      ],
    ),
  );
  Widget _section(
    BuildContext context,
    String title,
    IconData icon,
    List<String> lines,
  ) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(line),
            ),
        ],
      ),
    ),
  );
}
