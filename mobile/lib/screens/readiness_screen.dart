import 'package:flutter/material.dart';

import '../models/sensor_zone.dart';
import '../services/firmware_csv_decoder.dart';

class ReadinessScreen extends StatefulWidget {
  const ReadinessScreen({super.key});
  @override
  State<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends State<ReadinessScreen> {
  FirmwareCsvDecoder? _result;
  RawSensorPacket? _latest;
  bool _practice = true;
  static const _maxCsvCharacters = 64000;
  final _csv = TextEditingController();

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  void _runPacketCheck({required bool practice}) {
    String row(int seq, {int rail = 0, int flat = 0}) =>
        '${seq * 20},$seq,100,200,300,400,500,600,700,800,$rail,$flat\n';
    final text = practice
        ? '${row(0)}${row(1)}${row(3, rail: 2, flat: 16)}${row(3)}bad packet\n'
        : _csv.text;
    final decoder = FirmwareCsvDecoder();
    RawSensorPacket? latest;
    for (var start = 0; start < text.length; start += 512) {
      final end = (start + 512).clamp(0, text.length);
      final packets = decoder.addChunk(text.substring(start, end));
      if (packets.isNotEmpty) latest = packets.last;
    }
    // Captures copied from a terminal may omit the final newline.
    final last = decoder.addChunk('\n');
    if (last.isNotEmpty) latest = last.last;
    setState(() {
      _result = decoder;
      _latest = latest;
      _practice = practice;
    });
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
                  'Insole channel check',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Text(
                  'Check eight raw channels using practice data or a pasted ESP32 capture. This check works offline and reports raw values and firmware flags.',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _runPacketCheck(practice: true),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run local packet check'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _csv,
                  maxLength: _maxCsvCharacters,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'ESP32 CSV capture',
                    hintText: 'Paste a short capture from the serial monitor',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _runPacketCheck(practice: false),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Check pasted capture'),
                ),
                if (_result case final result?) ...[
                  const SizedBox(height: 12),
                  Text(_practice ? 'Built-in practice data' : 'Pasted capture'),
                  Text(
                    '${result.acceptedPackets} accepted, '
                    '${result.missingPackets} missing, '
                    '${result.rejectedLines} rejected',
                  ),
                  if (_latest case final packet?) ...[
                    const Text('Latest packet (raw ADC counts)'),
                    for (var zone = 0; zone < packet.adc.length; zone++)
                      Builder(
                        builder: (context) {
                          final mask = 1 << zone;
                          final flags = [
                            if (packet.nearRailMask & mask != 0)
                              'Near ADC rail',
                            if (packet.staticMask & mask != 0) 'Flat channel',
                          ];
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(SensorZone.values[zone].label),
                            subtitle: flags.isEmpty
                                ? null
                                : Text(flags.join(', ')),
                            trailing: Text('${packet.adc[zone]}'),
                          );
                        },
                      ),
                  ] else
                    const Text('No valid packets. Check the CSV format.'),
                ],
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
