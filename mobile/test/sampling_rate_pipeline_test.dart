import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/session_pipeline_diagnostics.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/session_export_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  group('Sampling Rate & Pipeline Diagnostics (Stages A - F)', () {
    test('SimulatedSensorDataSource emits monotonic timestamps based on actual elapsed time', () async {
      final source = SimulatedSensorDataSource(sampleInterval: const Duration(milliseconds: 20));
      final frames = <SensorFrame>[];
      final sub = source.frames.listen(frames.add);

      final startTime = DateTime.now();
      await source.start();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await source.stop();
      await sub.cancel();

      expect(frames.length, greaterThanOrEqualTo(4));
      expect(source.callbacksExecuted, frames.length);
      expect(source.framesGenerated, frames.length);
      expect(source.framesEmitted, frames.length);

      // Verify strictly monotonic timestamps and non-synthetic intervals
      for (var i = 1; i < frames.length; i++) {
        final prev = frames[i - 1];
        final curr = frames[i];

        expect(curr.sequence, equals(prev.sequence + 1));
        expect(
          curr.timestamp.isAfter(prev.timestamp) ||
              curr.timestamp.isAtSameMomentAs(prev.timestamp),
          isTrue,
        );
        expect(
          curr.timestamp.isAfter(startTime) || curr.timestamp.isAtSameMomentAs(startTime),
          isTrue,
        );
        if (curr.generationElapsed != null && prev.generationElapsed != null) {
          expect(curr.generationElapsed!, greaterThanOrEqualTo(prev.generationElapsed!));
        }
      }
    });

    test('SessionController tracks all pipeline stages A through F without frame loss', () async {
      final storage = InMemorySessionStorage();
      final repository = SessionRepository(storage);
      final source = SimulatedSensorDataSource(sampleInterval: const Duration(milliseconds: 20));
      final controller = SessionController(
        repository: repository,
        sensorSource: source,
        uiNotificationInterval: const Duration(milliseconds: 10),
      );
      await controller.initialize();

      final started = await controller.start();
      expect(started, isTrue);

      // Record for 150 ms (~7-8 frames at 20 ms)
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final session = await controller.stop();
      expect(session, isNotNull);
      final s = session!;

      // Pipeline verification: Stages A - F
      expect(controller.framesReceived, s.frames.length);
      expect(controller.framesAccepted, s.frames.length);
      expect(controller.framesPersisted, s.frames.length);

      final diag = s.diagnostics;
      expect(diag, isNotNull);
      expect(diag!.targetFrequencyHz, 50.0);
      expect(diag.configuredIntervalMs, 20);
      expect(diag.callbacksExecuted, s.frames.length);
      expect(diag.framesGenerated, s.frames.length);
      expect(diag.framesEmitted, s.frames.length);
      expect(diag.framesReceived, s.frames.length);
      expect(diag.framesAccepted, s.frames.length);
      expect(diag.framesPersisted, s.frames.length);
      expect(diag.hasDroppedFrames, isFalse);

      // Observed frequency formula check: (sampleCount * 1000) / activeDurationMs
      final expectedObservedHz = (s.metrics.sampleCount * 1000.0) / s.activeDuration.inMilliseconds;
      expect(s.observedFrequencyHz, closeTo(expectedObservedHz, 0.01));

      // Timestamps must carry receivedAt from controller
      expect(s.frames.every((f) => f.receivedAt != null), isTrue);

      controller.dispose();
    });

    test('Pause and resume maintains strictly monotonic active duration without clock drift', () async {
      final storage = InMemorySessionStorage();
      final repository = SessionRepository(storage);
      final source = SimulatedSensorDataSource(sampleInterval: const Duration(milliseconds: 20));
      final controller = SessionController(
        repository: repository,
        sensorSource: source,
      );
      await controller.initialize();

      await controller.start();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      await controller.pause();
      final pausedDuration = controller.activeDuration;

      // Sleep during pause (should NOT count toward active duration)
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(controller.activeDuration, equals(pausedDuration));

      await controller.resume();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final session = await controller.stop();
      expect(session, isNotNull);

      // Active duration should be roughly 160 ms (80 + 80), definitely less than 240 ms
      expect(session!.activeDuration.inMilliseconds, lessThan(250));
      expect(session.activeDuration.inMilliseconds, greaterThanOrEqualTo(100));

      controller.dispose();
    });

    test('First-to-last frame span and observed frequency are calculated accurately in export', () async {
      final source = SimulatedSensorDataSource();
      final startTime = DateTime(2026, 11, 4, 20, 51, 30);
      const frameCount = 50;
      // Simulate real 38 ms intervals (as observed on Moto G57 Power)
      final frames = List<SensorFrame>.generate(frameCount, (index) {
        final elapsed = Duration(milliseconds: index * 38);
        final sample = source.frameAt(elapsed, sequence: index);
        return SensorFrame(
          timestamp: startTime.add(elapsed),
          sequence: index,
          loads: sample.loads,
          generationElapsed: elapsed,
          receivedAt: startTime.add(elapsed),
        );
      });

      const totalActiveMs = (frameCount - 1) * 38; // 1862 ms
      final session = WalkingSession(
        id: 17,
        startedAt: startTime,
        endedAt: startTime.add(const Duration(milliseconds: totalActiveMs)),
        activeDuration: const Duration(milliseconds: totalActiveMs),
        isSimulated: true,
        frames: frames,
        metrics: const AnalyticsService().calculate(
          frames: frames,
          activeDuration: const Duration(milliseconds: totalActiveMs),
        ),
        diagnostics: const SessionPipelineDiagnostics(
          targetFrequencyHz: 50.0,
          configuredIntervalMs: 20,
          scheduledTicks: 93, // 1862 / 20 = ~93 ticks
          callbacksExecuted: frameCount,
          framesGenerated: frameCount,
          framesEmitted: frameCount,
          framesReceived: frameCount,
          framesAccepted: frameCount,
          framesPersisted: frameCount,
          activeDurationMs: totalActiveMs,
          observedFrequencyHz: (frameCount * 1000.0) / totalActiveMs,
          firstToLastSpanMs: totalActiveMs,
          firstToLastSpanFrequencyHz: ((frameCount - 1) * 1000.0) / totalActiveMs,
        ),
      );

      // Verification of observed rate and span rate
      // 50 frames / 1.862 s = 26.85 Hz
      expect(session.observedFrequencyHz, closeTo(26.85, 0.1));
      expect(session.firstToLastSpanFrequencyHz, closeTo(26.31, 0.1));
      expect(session.firstToLastSpanMs, equals(1862));

      // Test CSV export contains actual rates and span
      const exportService = SessionExportService();
      final csv = exportService.buildCsv(session);
      expect(csv, contains('# Target Acquisition Rate: 50.0 Hz'));
      expect(csv, contains('# Observed Acquisition Rate: 26.9 Hz'));
      expect(csv, contains('# First-to-Last Frame Span: 1862 ms (26.3 Hz)'));
      expect(csv, contains('Timing Methodology:'));

      // Test JSON export contains acquisition diagnostics
      final jsonStr = exportService.buildJson(session);
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      final sessionJson = decoded['session'] as Map<String, dynamic>;
      expect(sessionJson['target_frequency_hz'], 50.0);
      expect(sessionJson['observed_frequency_hz'], closeTo(26.85, 0.1));
      expect(sessionJson['first_to_last_span_ms'], 1862);
      expect(sessionJson['first_to_last_span_frequency_hz'], closeTo(26.31, 0.1));

      final diagJson = sessionJson['diagnostics'] as Map<String, dynamic>;
      expect(diagJson['callbacks_executed'], frameCount);
      expect(diagJson['scheduled_ticks'], 93);
      expect(diagJson['has_missed_ticks'], isTrue);
      expect(diagJson['missed_ticks'], 43); // 93 - 50 = 43
      expect(diagJson['has_dropped_frames'], isFalse);
    });

    test('SamplingIntervalStats computes accurate distribution: mean, median, min, max, and delays', () {
      final startTime = DateTime(2026, 11, 4, 20, 51, 30);
      // Construct 5 frames with known intervals: 20 ms, 20 ms, 45 ms (delay), 20 ms
      final frames = <SensorFrame>[
        SensorFrame(
          timestamp: startTime,
          sequence: 0,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
        SensorFrame(
          timestamp: startTime.add(const Duration(milliseconds: 20)),
          sequence: 1,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
        SensorFrame(
          timestamp: startTime.add(const Duration(milliseconds: 40)),
          sequence: 2,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
        SensorFrame(
          timestamp: startTime.add(const Duration(milliseconds: 85)), // 45 ms interval
          sequence: 3,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
        SensorFrame(
          timestamp: startTime.add(const Duration(milliseconds: 105)), // 20 ms interval
          sequence: 4,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
      ];

      final stats = SamplingIntervalStats.compute(frames, configuredIntervalMs: 20);
      expect(stats, isNotNull);
      // intervals: [20, 20, 45, 20]. sum = 105. mean = 105 / 4 = 26.25 ms
      expect(stats!.meanIntervalMs, 26.25);
      // sorted: [20, 20, 20, 45]. median of 4 items = (20 + 20) / 2 = 20.0 ms
      expect(stats.medianIntervalMs, 20.0);
      expect(stats.minIntervalMs, 20);
      expect(stats.maxIntervalMs, 45);
      expect(stats.significantDelaysCount, 1); // 45 ms >= 40 ms
      expect(stats.totalIntervalsCount, 4);
    });

    test('Session 18 diagnostic scenario: scheduledTicks mathematically exceeds delayed callbacks and never reports 0 missed ticks', () {
      const activeMs = 31450;
      const intervalMs = 20;
      const callbacks = 910;

      const scheduled = activeMs ~/ intervalMs; // 1572
      expect(scheduled, 1572);

      const diag = SessionPipelineDiagnostics(
        targetFrequencyHz: 50.0,
        configuredIntervalMs: intervalMs,
        scheduledTicks: scheduled,
        callbacksExecuted: callbacks,
        framesGenerated: callbacks,
        framesEmitted: callbacks,
        framesReceived: callbacks,
        framesAccepted: callbacks,
        framesPersisted: callbacks,
        activeDurationMs: activeMs,
        observedFrequencyHz: (callbacks * 1000.0) / activeMs,
      );

      expect(diag.scheduledTicks, 1572);
      expect(diag.callbacksExecuted, 910);
      expect(diag.hasMissedTicks, isTrue);
      expect(diag.missedTicks, 662); // 1572 - 910 = 662 missed ticks! Never 0!
      expect(diag.hasDroppedFrames, isFalse);
    });
  });
}
