import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/models/session_metrics.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/session_replay_screen.dart';
import 'package:smartsol_mobile/screens/session_summary_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/session_replay_controller.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';
import 'package:smartsol_mobile/widgets/foot_pressure_map.dart';

import 'support/session_fixture.dart';

class _NoopGateway implements BackendGateway {
  @override
  Future<BackendHealth> checkHealth() async => throw UnimplementedError();

  @override
  Future<BackendGeminiStatus> fetchGeminiStatus() async =>
      throw UnimplementedError();

  @override
  Future<BackendModelStatus> fetchModelStatus() async =>
      throw UnimplementedError();

  @override
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  ) async => throw UnimplementedError();

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async => throw UnimplementedError();
}

List<SensorFrame> _buildVariableFrames() {
  final startTime = DateTime(2026, 11, 5, 10, 0, 0);
  // Deliberately irregular intervals: 20ms, 40ms, 15ms, 25ms, 10ms
  final offsetsMs = <int>[0, 20, 60, 75, 100, 110];
  return List<SensorFrame>.generate(offsetsMs.length, (index) {
    final isSwing = index == 2; // Frame 2 is a swing/low-load frame
    return SensorFrame(
      timestamp: startTime.add(Duration(milliseconds: offsetsMs[index])),
      sequence: index,
      loads: isSwing
          ? List<double>.filled(8, 0.0)
          : List<double>.generate(8, (z) => 20.0 + (z * 5.0) + (index * 2.0)),
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ───────────────────────────────────────────────────────────────────────────
  // 1. SessionReplayController Unit Tests (Deterministic Fake Async)
  // ───────────────────────────────────────────────────────────────────────────
  group('SessionReplayController — Deterministic Unit Tests', () {
    test('initial state handles frames and precomputes CoL correctly', () {
      final frames = _buildVariableFrames();
      final controller = SessionReplayController(frames: frames);

      expect(controller.totalFrames, 6);
      expect(controller.currentIndex, 0);
      expect(controller.isPlaying, isFalse);
      expect(controller.playbackSpeed, 1.0);
      expect(controller.isAtEnd, isFalse);
      expect(controller.currentFrame, frames.first);
      expect(controller.currentCol, isNotNull);
      expect(controller.totalDuration, const Duration(milliseconds: 110));
      expect(controller.currentElapsedDuration, Duration.zero);
      expect(controller.progress, 0.0);

      controller.dispose();
    });

    test('handles empty and single-frame sessions safely', () {
      final emptyController = SessionReplayController(
        frames: const <SensorFrame>[],
      );
      expect(emptyController.totalFrames, 0);
      expect(emptyController.hasFrames, isFalse);
      expect(emptyController.currentFrame, isNull);
      expect(emptyController.currentCol, isNull);
      expect(emptyController.totalDuration, Duration.zero);
      expect(emptyController.progress, 0.0);

      // Play on empty does nothing
      emptyController.play();
      expect(emptyController.isPlaying, isFalse);
      emptyController.dispose();

      final singleFrame = <SensorFrame>[
        SensorFrame(
          timestamp: DateTime(2026, 11, 5, 10),
          sequence: 0,
          loads: List<double>.filled(8, 20.0),
        ),
      ];
      final singleController = SessionReplayController(frames: singleFrame);
      expect(singleController.totalFrames, 1);
      expect(singleController.isAtEnd, isTrue);
      singleController.play();
      expect(singleController.isPlaying, isFalse);
      singleController.dispose();
    });

    test('play, pause, togglePlayPause and reset control playback', () {
      final frames = _buildVariableFrames();
      final controller = SessionReplayController(frames: frames);

      var notifiedCount = 0;
      controller.addListener(() => notifiedCount++);

      controller.play();
      expect(controller.isPlaying, isTrue);

      controller.pause();
      expect(controller.isPlaying, isFalse);

      controller.togglePlayPause();
      expect(controller.isPlaying, isTrue);

      controller.togglePlayPause();
      expect(controller.isPlaying, isFalse);

      controller.seekToFrame(3);
      expect(controller.currentIndex, 3);

      controller.reset();
      expect(controller.currentIndex, 0);
      expect(controller.isPlaying, isFalse);
      expect(notifiedCount, greaterThan(0));

      controller.dispose();
    });

    test('stepForward and stepBackward navigate single frames and pause', () {
      final frames = _buildVariableFrames();
      final controller = SessionReplayController(frames: frames);

      controller.stepForward();
      expect(controller.currentIndex, 1);
      expect(controller.isPlaying, isFalse);

      controller.stepForward();
      expect(controller.currentIndex, 2);

      controller.stepBackward();
      expect(controller.currentIndex, 1);

      // Boundary: step backward at 0 stays at 0
      controller.reset();
      controller.stepBackward();
      expect(controller.currentIndex, 0);

      controller.dispose();
    });

    test('seekToFrame and seekToProgress correctly map position', () {
      final frames = _buildVariableFrames();
      final controller = SessionReplayController(frames: frames);

      controller.seekToFrame(4);
      expect(controller.currentIndex, 4);

      // Clamps out-of-bounds
      controller.seekToFrame(999);
      expect(controller.currentIndex, 5);

      controller.seekToProgress(0.0);
      expect(controller.currentIndex, 0);

      controller.seekToProgress(0.5); // 5 * 0.5 = 2.5 -> round to 3 or 2
      expect(controller.currentIndex, inInclusiveRange(2, 3));

      controller.seekToProgress(1.0);
      expect(controller.currentIndex, 5);

      controller.dispose();
    });

    test('undefined CoL during low-load frames returns null', () {
      final frames = _buildVariableFrames();
      final controller = SessionReplayController(frames: frames);

      // Frame 0 has load >= 5.0 -> CoL is defined
      controller.seekToFrame(0);
      expect(controller.currentCol, isNotNull);

      // Frame 2 was built with zeros (swing phase, load < 5.0) -> CoL is null
      controller.seekToFrame(2);
      expect(controller.currentCol, isNull);

      controller.dispose();
    });

    test('playback speed selector updates multiplier', () {
      final frames = _buildVariableFrames();
      final controller = SessionReplayController(frames: frames);

      controller.setPlaybackSpeed(0.5);
      expect(controller.playbackSpeed, 0.5);

      controller.setPlaybackSpeed(2.0);
      expect(controller.playbackSpeed, 2.0);

      // Invalid negative or zero speeds are rejected
      controller.setPlaybackSpeed(-1.0);
      expect(controller.playbackSpeed, 2.0);

      controller.dispose();
    });

    testWidgets('advances through variable frame intervals deterministically', (
      tester,
    ) async {
      final frames = _buildVariableFrames();
      // Offsets: 0ms, 20ms, 60ms, 75ms, 100ms, 110ms
      final controller = SessionReplayController(frames: frames);

      controller.play();
      expect(controller.isPlaying, isTrue);
      expect(controller.currentIndex, 0);

      // Advance by 20ms -> moves to frame 1
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.currentIndex, 1);

      // Advance by 40ms (60 - 20) -> moves to frame 2
      await tester.pump(const Duration(milliseconds: 40));
      expect(controller.currentIndex, 2);

      // Advance by 15ms (75 - 60) -> moves to frame 3
      await tester.pump(const Duration(milliseconds: 15));
      expect(controller.currentIndex, 3);

      // Advance by 25ms (100 - 75) -> moves to frame 4
      await tester.pump(const Duration(milliseconds: 25));
      expect(controller.currentIndex, 4);

      // Advance by 10ms (110 - 100) -> moves to frame 5 (end)
      await tester.pump(const Duration(milliseconds: 10));
      expect(controller.currentIndex, 5);
      expect(controller.isAtEnd, isTrue);
      expect(controller.isPlaying, isFalse);

      controller.dispose();
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // 2. SessionReplayScreen Widget & UI Tests
  // ───────────────────────────────────────────────────────────────────────────
  group('SessionReplayScreen Widget UI Tests', () {
    late WalkingSession testSession;

    setUp(() {
      testSession = simulatedSession(frameCount: 35);
    });

    testWidgets(
      'renders foot visualization, 8 zones, time scrubber, and controls',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SessionReplayScreen(session: testSession),
          ),
        );
        await tester.pumpAndSettle();

        // Header info & Demo banner
        expect(find.text('Session Replay'), findsOneWidget);
        expect(find.text('Demo — simulated pressure'), findsOneWidget);

        // Foot Pressure Map is present
        expect(find.byType(FootPressureMap), findsOneWidget);

        // 8-zone instant load grid items
        for (final zone in SensorZone.values) {
          expect(find.text(zone.shortLabel), findsOneWidget);
        }

        // Timeline Slider & play button
        expect(find.byType(Slider), findsOneWidget);
        expect(find.byIcon(Icons.play_arrow), findsOneWidget);
        expect(find.byIcon(Icons.replay), findsOneWidget);
        expect(find.byIcon(Icons.skip_next), findsOneWidget);
        expect(find.byIcon(Icons.skip_previous), findsOneWidget);

        // Speed dropdown/segmented button
        expect(find.text('1x'), findsWidgets);

        // Disclaimer
        expect(
          find.text(
            'Replay of simulated demo data. Pressures in kPa are approximate (full scale 400 kPa) and not a calibrated or clinical measurement.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('play/pause button toggles state and icon', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SessionReplayScreen(session: testSession),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byIcon(Icons.play_arrow), 100);

      // Tap Play
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();

      // Should now show Pause icon
      expect(find.byIcon(Icons.pause), findsOneWidget);

      // Tap Pause
      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump();

      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });

    testWidgets(
      'step forward and step backward advance and rewind single frames',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SessionReplayScreen(session: testSession),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(find.byIcon(Icons.skip_next), 100);
        expect(find.textContaining('Frame 1 of 35'), findsOneWidget);

        // Tap next frame
        await tester.tap(find.byIcon(Icons.skip_next));
        await tester.pump();
        expect(find.textContaining('Frame 2 of 35'), findsOneWidget);

        // Tap next frame again
        await tester.tap(find.byIcon(Icons.skip_next));
        await tester.pump();
        expect(find.textContaining('Frame 3 of 35'), findsOneWidget);

        // Tap previous frame
        await tester.tap(find.byIcon(Icons.skip_previous));
        await tester.pump();
        expect(find.textContaining('Frame 2 of 35'), findsOneWidget);

        // Tap reset
        await tester.tap(find.byIcon(Icons.replay));
        await tester.pump();
        expect(find.textContaining('Frame 1 of 35'), findsOneWidget);
      },
    );

    testWidgets('timeline slider scrubbing updates frame position', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SessionReplayScreen(session: testSession),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.byType(Slider), 100);

      // Drag slider forward
      final sliderFinder = find.byType(Slider);
      await tester.drag(sliderFinder, const Offset(150, 0));
      await tester.pumpAndSettle();

      // Frame should have advanced past frame 1
      expect(find.textContaining('Frame 1 of 35'), findsNothing);
    });

    testWidgets('renders empty state cleanly when session has zero frames', (
      tester,
    ) async {
      final emptySession = WalkingSession(
        id: 88,
        startedAt: DateTime.now(),
        endedAt: DateTime.now(),
        activeDuration: Duration.zero,
        isSimulated: true,
        frames: const <SensorFrame>[],
        metrics: const SessionMetrics(
          sampleCount: 0,
          estimatedSteps: 0,
          cadenceStepsPerMinute: null,
          averageByZone: <SensorZone, double>{},
          minimumByZone: <SensorZone, double>{},
          maximumByZone: <SensorZone, double>{},
          regionalLoadIndices: <String, double>{},
          qualityFlags: <String>[],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SessionReplayScreen(session: emptySession),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No frames recorded'), findsOneWidget);
      expect(
        find.text(
          'This walking session contains no recorded sensor frames to replay.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'renders cleanly on compact 360 x 640 dp viewport without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SessionReplayScreen(session: testSession),
          ),
        );
        await tester.pumpAndSettle();

        // Verify no RenderFlex overflow
        expect(find.text('Session Replay'), findsOneWidget);
        expect(find.byType(FootPressureMap), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);
      },
    );

    testWidgets('renders correctly in dark theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: SessionReplayScreen(session: testSession),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Session Replay'), findsOneWidget);
      expect(find.byType(FootPressureMap), findsOneWidget);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // 3. Navigation from SessionSummaryScreen Integration
  // ───────────────────────────────────────────────────────────────────────────
  group('SessionSummaryScreen to Replay Navigation', () {
    testWidgets(
      'tapping Replay session recording navigates to SessionReplayScreen',
      (tester) async {
        final storage = InMemorySessionStorage();
        final repository = SessionRepository(storage);
        final controller = SessionController(
          repository: repository,
          sensorSource: SimulatedSensorDataSource(),
        );
        await controller.initialize();
        final session = simulatedSession(frameCount: 30);
        await repository.save(session);
        await controller.refreshHistory();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SessionSummaryScreen(
              controller: controller,
              session: session,
              backend: _NoopGateway(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Look for the "Replay session recording" button
        final replayButton = find.text('Replay session recording');
        expect(replayButton, findsOneWidget);

        await tester.tap(replayButton);
        await tester.pumpAndSettle();

        // Replay screen should now be visible
        expect(find.byType(SessionReplayScreen), findsOneWidget);
        expect(find.text('Session Replay'), findsOneWidget);

        controller.dispose();
      },
    );
  });
}
