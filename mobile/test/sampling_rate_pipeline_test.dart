import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/session_pipeline_diagnostics.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/sensor_data_source.dart';
import 'package:smartsol_mobile/services/session_export_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  group('Sampling Rate & Pipeline Diagnostics (Stages A - F)', () {
    test('SimulatedSensorDataSource emits monotonic timestamps based on actual elapsed time', () async {
      final source = SimulatedSensorDataSource(
        sampleInterval: const Duration(milliseconds: 20),
      );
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
          curr.timestamp.isAfter(startTime) ||
              curr.timestamp.isAtSameMomentAs(startTime),
          isTrue,
        );
        if (curr.generationElapsed != null && prev.generationElapsed != null) {
          expect(
            curr.generationElapsed!,
            greaterThanOrEqualTo(prev.generationElapsed!),
          );
        }
      }
    });

    test('SessionController tracks all pipeline stages A through F without frame loss', () async {
      final storage = InMemorySessionStorage();
      final repository = SessionRepository(storage);
      final source = SimulatedSensorDataSource(
        sampleInterval: const Duration(milliseconds: 20),
      );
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
      final expectedObservedHz =
          (s.metrics.sampleCount * 1000.0) / s.activeDuration.inMilliseconds;
      expect(s.observedFrequencyHz, closeTo(expectedObservedHz, 0.01));

      // Timestamps must carry receivedAt from controller
      expect(s.frames.every((f) => f.receivedAt != null), isTrue);

      controller.dispose();
    });

    test('Pause and resume maintains strictly monotonic active duration without clock drift', () async {
      final storage = InMemorySessionStorage();
      final repository = SessionRepository(storage);
      final source = SimulatedSensorDataSource(
        sampleInterval: const Duration(milliseconds: 20),
      );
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
          firstToLastSpanFrequencyHz:
              ((frameCount - 1) * 1000.0) / totalActiveMs,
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
      expect(
        sessionJson['first_to_last_span_frequency_hz'],
        closeTo(26.31, 0.1),
      );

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
          timestamp: startTime.add(
            const Duration(milliseconds: 85),
          ), // 45 ms interval
          sequence: 3,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
        SensorFrame(
          timestamp: startTime.add(
            const Duration(milliseconds: 105),
          ), // 20 ms interval
          sequence: 4,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        ),
      ];

      final stats = SamplingIntervalStats.compute(
        frames,
        configuredIntervalMs: 20,
      );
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

    test('Session 19 export consistency: CSV headers and JSON diagnostics match microsecond frame timestamps exactly', () {
      const frameCount = 1759;
      const activeMs = 35206;
      final startTime = DateTime(2026, 11, 4, 21, 23, 10, 500, 123);

      // Construct 1759 frames with microsecond timing variations modeled after Session 19:
      // mean ~ 20.000 ms, min ~ 6.772 ms, max ~ 33.159 ms, no intervals >= 40 ms.
      final frames = <SensorFrame>[];
      var currentUs = 0;
      frames.add(
        SensorFrame(
          timestamp: startTime,
          sequence: 0,
          loads: const [12.0, 14.0, 10.0, 18.0, 20.0, 15.0, 11.0, 13.0],
        ),
      );

      // Generate realistic microsecond intervals with Session 19 characteristics:
      // min = 6.772 ms, max = 33.159 ms, median = 19.982 ms, mean = ~20.000 ms.
      for (var i = 1; i < frameCount; i++) {
        int intervalUs;
        if (i == 1) {
          intervalUs = 6772; // min interval (6.772 ms)
        } else if (i == 2) {
          intervalUs = 33159; // max interval (33.159 ms)
        } else if (i % 3 == 0) {
          intervalUs = 20036; // 20.036 ms
        } else {
          intervalUs = 19982; // 19.982 ms (majority makes median 19.982 ms)
        }
        currentUs += intervalUs;
        frames.add(
          SensorFrame(
            timestamp: startTime.add(Duration(microseconds: currentUs)),
            sequence: i,
            loads: const [12.0, 14.0, 10.0, 18.0, 20.0, 15.0, 11.0, 13.0],
          ),
        );
      }

      final intervalStats = SamplingIntervalStats.compute(
        frames,
        configuredIntervalMs: 20,
      )!;
      final firstToLastSpanMs = frames.last.timestamp
          .difference(frames.first.timestamp)
          .inMilliseconds;

      final session = WalkingSession(
        id: 19,
        startedAt: startTime,
        endedAt: startTime.add(const Duration(milliseconds: activeMs)),
        activeDuration: const Duration(milliseconds: activeMs),
        isSimulated: true,
        frames: frames,
        metrics: const AnalyticsService().calculate(
          frames: frames,
          activeDuration: const Duration(milliseconds: activeMs),
        ),
        diagnostics: SessionPipelineDiagnostics(
          targetFrequencyHz: 50.0,
          configuredIntervalMs: 20,
          scheduledTicks: activeMs ~/ 20,
          callbacksExecuted: frameCount,
          framesGenerated: frameCount,
          framesEmitted: frameCount,
          framesReceived: frameCount,
          framesAccepted: frameCount,
          framesPersisted: frameCount,
          activeDurationMs: activeMs,
          observedFrequencyHz: (frameCount * 1000.0) / activeMs,
          firstToLastSpanMs: firstToLastSpanMs,
          firstToLastSpanFrequencyHz:
              ((frameCount - 1) * 1000.0) / firstToLastSpanMs,
          intervalStats: intervalStats,
        ),
      );

      const exportService = SessionExportService();
      final csv = exportService.buildCsv(session);
      final jsonStr = exportService.buildJson(session);

      // 1. Independently parse CSV rows and extract timestamp_iso
      final csvLines = csv.trim().split('\n');
      final dataRows = csvLines
          .where(
            (line) =>
                !line.startsWith('#') && !line.startsWith('timestamp_iso'),
          )
          .toList();
      expect(dataRows.length, frameCount);

      final independentCsvIntervals = <double>[];
      DateTime? previousCsvTime;
      for (final row in dataRows) {
        final cols = row.split(',');
        final timeIso = cols[0];
        final time = DateTime.parse(timeIso);
        if (previousCsvTime != null) {
          final diffUs = time.difference(previousCsvTime).inMicroseconds;
          independentCsvIntervals.add(diffUs / 1000.0);
        }
        previousCsvTime = time;
      }
      expect(independentCsvIntervals.length, frameCount - 1);

      final independentCsvMean =
          independentCsvIntervals.reduce((a, b) => a + b) /
          independentCsvIntervals.length;
      independentCsvIntervals.sort();
      final mid = independentCsvIntervals.length ~/ 2;
      final double independentCsvMedian =
          independentCsvIntervals.length % 2 == 1
          ? independentCsvIntervals[mid]
          : (independentCsvIntervals[mid - 1] + independentCsvIntervals[mid]) /
                2.0;
      final independentCsvMin = independentCsvIntervals.first;
      final independentCsvMax = independentCsvIntervals.last;

      // Extract CSV header comment lines
      final meanHeaderLine = csvLines.firstWhere(
        (line) => line.startsWith('# Mean Frame Interval:'),
      );
      final medianHeaderLine = csvLines.firstWhere(
        (line) => line.startsWith('# Median Frame Interval:'),
      );
      final minMaxHeaderLine = csvLines.firstWhere(
        (line) => line.startsWith('# Min / Max Frame Interval:'),
      );

      final headerMean = double.parse(
        meanHeaderLine.replaceAll(RegExp(r'[^0-9.]'), ''),
      );
      final headerMedian = double.parse(
        medianHeaderLine.replaceAll(RegExp(r'[^0-9.]'), ''),
      );
      final minMaxParts = minMaxHeaderLine.split(':')[1].split('/');
      final headerMin = double.parse(
        minMaxParts[0].replaceAll(RegExp(r'[^0-9.]'), ''),
      );
      final headerMax = double.parse(
        minMaxParts[1].replaceAll(RegExp(r'[^0-9.]'), ''),
      );

      // The CSV header statistics must match independent frame timestamp calculations within 0.001 ms!
      expect(headerMean, closeTo(independentCsvMean, 0.001));
      expect(headerMedian, closeTo(independentCsvMedian, 0.001));
      expect(headerMin, closeTo(independentCsvMin, 0.001));
      expect(headerMax, closeTo(independentCsvMax, 0.001));
      expect(headerMean, closeTo(20.000, 0.01));
      expect(headerMedian, closeTo(19.982, 0.01));
      expect(headerMin, closeTo(6.772, 0.001));
      expect(headerMax, closeTo(33.159, 0.001));

      // 2. Independently parse JSON and verify diagnostics and timestamps
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      final sessionJson = decoded['session'] as Map<String, dynamic>;
      final diagJson = sessionJson['diagnostics'] as Map<String, dynamic>;
      final distJson =
          diagJson['sampling_interval_distribution'] as Map<String, dynamic>;

      expect(distJson['mean_interval_ms'], closeTo(independentCsvMean, 0.001));
      expect(
        distJson['median_interval_ms'],
        closeTo(independentCsvMedian, 0.001),
      );
      expect(distJson['min_interval_ms'], closeTo(independentCsvMin, 0.001));
      expect(distJson['max_interval_ms'], closeTo(independentCsvMax, 0.001));
      expect(distJson['significant_delays_count'], 0);
      expect(distJson['total_intervals_count'], frameCount - 1);

      // Verify canonical frame timestamps between CSV and JSON are identical
      final jsonFrames = sessionJson['frames'] as List<dynamic>;
      expect(jsonFrames.length, frameCount);
      for (var i = 0; i < frameCount; i++) {
        final csvRow = dataRows[i].split(',');
        final jsonFrame = jsonFrames[i] as Map<String, dynamic>;
        expect(csvRow[0], equals(jsonFrame['timestamp']));
        expect(int.parse(csvRow[2]), equals(jsonFrame['sequence']));
      }
    });

    test('Historical session with null diagnostics computes complete diagnostics dynamically for CSV and JSON', () {
      final startTime = DateTime(2026, 11, 4, 10, 0, 0);
      const frameCount = 100;
      final frames = List<SensorFrame>.generate(frameCount, (index) {
        return SensorFrame(
          timestamp: startTime.add(Duration(milliseconds: index * 20)),
          sequence: index,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        );
      });

      // Session without diagnostics object (e.g. from older database version)
      final sessionWithoutDiag = WalkingSession(
        id: 10,
        startedAt: startTime,
        endedAt: startTime.add(const Duration(milliseconds: 2000)),
        activeDuration: const Duration(milliseconds: 2000),
        isSimulated: true,
        frames: frames,
        metrics: const AnalyticsService().calculate(
          frames: frames,
          activeDuration: const Duration(milliseconds: 2000),
        ),
        diagnostics: null, // explicitly null
      );

      expect(sessionWithoutDiag.diagnostics, isNull);
      final effective = sessionWithoutDiag.effectiveDiagnostics;
      expect(effective.intervalStats, isNotNull);
      expect(effective.intervalStats!.meanIntervalMs, 20.0);
      expect(effective.intervalStats!.medianIntervalMs, 20.0);
      expect(effective.intervalStats!.minIntervalMs, 20.0);
      expect(effective.intervalStats!.maxIntervalMs, 20.0);
      expect(effective.intervalStats!.significantDelaysCount, 0);
      expect(effective.callbacksExecuted, 100);
      expect(effective.framesPersisted, 100);

      const exportService = SessionExportService();
      final csv = exportService.buildCsv(sessionWithoutDiag);
      expect(csv, contains('# Mean Frame Interval: 20.000 ms'));
      expect(csv, contains('# Median Frame Interval: 20.000 ms'));
      expect(
        csv,
        contains('# Min / Max Frame Interval: 20.000 ms / 20.000 ms'),
      );

      final jsonStr = exportService.buildJson(sessionWithoutDiag);
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      final sessionJson = decoded['session'] as Map<String, dynamic>;
      expect(sessionJson.containsKey('diagnostics'), isTrue);
      expect(sessionJson['diagnostics']['callbacks_executed'], 100);
      expect(
        sessionJson['diagnostics']['sampling_interval_distribution']['mean_interval_ms'],
        20.0,
      );
    });

    test('Session 21 pipeline diagnostics scenario: trailing frame during asynchronous stop teardown is received but safely rejected without dropping session frames', () {
      const activeMs = 32960;
      const intervalMs = 20;
      const scheduledTicks = 1648;
      const callbacks = 1646;
      const framesAccepted = 1645;

      const diag = SessionPipelineDiagnostics(
        targetFrequencyHz: 50.0,
        configuredIntervalMs: intervalMs,
        scheduledTicks: scheduledTicks,
        callbacksExecuted: callbacks,
        framesGenerated: callbacks,
        framesEmitted: callbacks,
        framesReceived: callbacks,
        framesAccepted: framesAccepted,
        framesPersisted: framesAccepted,
        activeDurationMs: activeMs,
        observedFrequencyHz: (framesAccepted * 1000.0) / activeMs,
      );

      // Verify that 2 scheduled ticks were missed (1648 scheduled - 1646 executed = 2 missed ticks)
      expect(diag.scheduledTicks, 1648);
      expect(diag.callbacksExecuted, 1646);
      expect(diag.hasMissedTicks, isTrue);
      expect(diag.missedTicks, 2);

      // Verify Stage A-D counters match isolate activity (1646)
      expect(diag.framesGenerated, 1646);
      expect(diag.framesEmitted, 1646);
      expect(diag.framesReceived, 1646);

      // Verify Stage E-F counters match session recording buffer (1645)
      expect(diag.framesAccepted, 1645);
      expect(diag.framesPersisted, 1645);

      // Verify hasDroppedFrames evaluates to false:
      // framesEmitted (1646) == framesReceived (1646) -> no stream drop
      // framesAccepted (1645) == framesPersisted (1645) -> no persistence drop
      // The 1-frame delta between received and accepted is an unaccepted post-stop trailing frame, NOT a dropped frame.
      expect(diag.hasDroppedFrames, isFalse);
    });

    test('SessionController safely rejects trailing frames received when phase is not recording and tracks framesReceived vs framesAccepted', () async {
      final storage = InMemorySessionStorage();
      final repository = SessionRepository(storage);
      final source = _ControllableSensorDataSource();
      final controller = SessionController(
        repository: repository,
        sensorSource: source,
      );
      await controller.initialize();

      await controller.start();
      expect(controller.phase, SessionPhase.recording);

      // Emit 3 frames during recording phase
      source.emitFrame(sequence: 0);
      source.emitFrame(sequence: 1);
      source.emitFrame(sequence: 2);

      expect(controller.framesReceived, 3);
      expect(controller.framesAccepted, 3);

      // Stop source with delay to allow a trailing frame during teardown
      final stopFuture = controller.stop();

      // Emit a trailing frame during teardown while phase is saving
      source.emitFrame(sequence: 3);

      final session = await stopFuture;
      expect(session, isNotNull);

      // Controller received 4 frames total, but accepted only the 3 recording frames
      expect(controller.framesReceived, 4);
      expect(controller.framesAccepted, 3);
      expect(session!.frames.length, 3);
      expect(session.diagnostics?.framesReceived, 4);
      expect(session.diagnostics?.framesAccepted, 3);
      expect(session.diagnostics?.framesPersisted, 3);
      expect(session.diagnostics?.hasDroppedFrames, isFalse);

      controller.dispose();
      await source.dispose();
    });
  });
}

class _ControllableSensorDataSource implements SensorDataSource {
  final StreamController<SensorFrame> _controller =
      StreamController<SensorFrame>.broadcast(sync: true);
  SensorStreamStatus _status = SensorStreamStatus.idle;

  @override
  Stream<SensorFrame> get frames => _controller.stream;

  @override
  SensorStreamStatus get status => _status;

  @override
  bool get isSimulated => true;

  void emitFrame({required int sequence}) {
    _controller.add(
      SensorFrame(
        timestamp: DateTime(2026).add(Duration(milliseconds: sequence * 20)),
        sequence: sequence,
        loads: const [10, 10, 10, 10, 10, 10, 10, 10],
      ),
    );
  }

  @override
  Future<void> start() async {
    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> pause() async {
    _status = SensorStreamStatus.paused;
  }

  @override
  Future<void> resume() async {
    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> stop() async {
    // Simulate brief asynchronous cross-isolate teardown delay
    await Future<void>.delayed(const Duration(milliseconds: 10));
    _status = SensorStreamStatus.idle;
  }

  @override
  Future<void> dispose() async {
    await _controller.close();
  }
}
