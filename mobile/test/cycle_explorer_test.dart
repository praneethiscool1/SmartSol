import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/gait_analysis.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/services/session_replay_controller.dart';
import 'package:smartsol_mobile/utils/pressure_units.dart';
import 'package:smartsol_mobile/widgets/cycle_explorer.dart';

void main() {
  test('load presentation converts to simulated demo kPa', () {
    expect(formatPressure(25.4), '102 kPa');
    expect(formatPressureValue(100), '400');
    expect(pressureBand(90), 'Very firm');
  });
  test('event navigation uses nearest timestamp with irregular spacing', () {
    final origin = DateTime(2026);
    final controller = SessionReplayController(
      frames: [
        for (final ms in [0, 20, 80, 150])
          SensorFrame(
            timestamp: origin.add(Duration(milliseconds: ms)),
            sequence: ms,
            loads: List.filled(8, 20.0),
          ),
      ],
    );
    addTearDown(controller.dispose);
    controller.play();
    controller.seekToOffset(const Duration(milliseconds: 75));
    expect(controller.currentIndex, 2);
    expect(controller.isPlaying, isFalse);
    controller.seekToOffset(const Duration(milliseconds: -10));
    expect(controller.currentIndex, 0);
    controller.seekToOffset(const Duration(seconds: 2));
    expect(controller.currentIndex, 3);
  });
  testWidgets('cycle event buttons expose the stored evidence', (tester) async {
    Duration? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CycleExplorer(
            cycles: const [
              DetectedGaitCycle(
                startOffsetMs: 20,
                peakOffsetMs: 80,
                endOffsetMs: 150,
                peakLoadIndex: 45,
              ),
            ],
            onSeek: (offset) => selected = offset,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Peak'));
    expect(selected, const Duration(milliseconds: 80));
    expect(find.textContaining('180 kPa'), findsOneWidget);
    expect(find.text('Cycle 1 of 1'), findsOneWidget);
  });
  testWidgets('empty and invalid cycles do not invent event navigation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CycleExplorer(
            cycles: const [],
            onSeek: (_) => fail('No event exists'),
          ),
        ),
      ),
    );
    expect(find.textContaining('No detected cycles'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CycleExplorer(
            cycles: const [
              DetectedGaitCycle(
                startOffsetMs: 100,
                peakOffsetMs: 50,
                endOffsetMs: 150,
                peakLoadIndex: 45,
              ),
            ],
            onSeek: (_) => fail('Invalid event'),
          ),
        ),
      ),
    );
    expect(find.textContaining('Inconsistent event timing'), findsOneWidget);
    expect(find.text('Peak'), findsNothing);
  });
}
