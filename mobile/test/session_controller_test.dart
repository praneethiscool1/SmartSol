import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/sensor_data_source.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  test(
    'controller records, pauses, resumes, saves, and deletes a demo',
    () async {
      final source = _ManualSensorDataSource();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: source,
      );
      await controller.initialize();

      expect(await controller.start(), isTrue);
      expect(await controller.start(), isFalse);
      source.emit(_frame(0));

      await controller.pause();
      expect(controller.phase, SessionPhase.paused);
      source.emit(_frame(1));

      await controller.resume();
      source.emit(_frame(2));
      final saved = await controller.stop();

      expect(saved, isNotNull);
      expect(saved!.isSimulated, isTrue);
      expect(saved.frames, hasLength(2));
      expect(controller.history, hasLength(1));

      await controller.deleteSession(saved.id!);
      expect(controller.history, isEmpty);
      controller.dispose();
    },
  );

  test(
    'preserves 100% of frames while throttling UI listener notifications',
    () async {
      final source = _ManualSensorDataSource();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: source,
        uiNotificationInterval: const Duration(milliseconds: 33),
      );
      await controller.initialize();

      var notificationCount = 0;
      controller.addListener(() {
        notificationCount++;
      });

      expect(await controller.start(), isTrue);
      // Reset count after start
      notificationCount = 0;

      // Rapidly emit 50 frames (simulating burst/high-frequency input)
      for (var i = 0; i < 50; i++) {
        source.emit(_frame(i));
      }

      // Ingestion preserves all frames immediately
      expect(controller.currentFrame?.sequence, 49);

      // Listener notifications during rapid burst must be throttled (significantly less than 50)
      expect(notificationCount, lessThan(10));

      final saved = await controller.stop();
      expect(saved, isNotNull);
      // 100% of frames preserved without downsampling or dropping
      expect(saved!.frames, hasLength(50));
      for (var i = 0; i < 50; i++) {
        expect(saved.frames[i].sequence, i);
      }

      controller.dispose();
    },
  );

  test(
    'saves a simulator frame delivered during the stop acknowledgement',
    () async {
      final source = _DrainingSimulator();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: source,
      );
      addTearDown(controller.dispose);
      await controller.initialize();
      expect(await controller.start(), isTrue);
      source.emit(_frame(0));

      final saving = controller.stop();
      expect(controller.phase, SessionPhase.saving);
      final session = (await saving)!;
      expect(session.frames.map((frame) => frame.sequence), [0, 1]);
      expect(controller.framesReceived, 2);
      expect(controller.framesAccepted, 2);
      expect(controller.framesPersisted, 2);
      expect(session.diagnostics?.hasDroppedFrames, isFalse);
    },
  );

  test('AnalyticsService calculate and calculateAsync yield identical results for >= 50 frames', () async {
    const analytics = AnalyticsService();
    final frames = List<SensorFrame>.generate(60, (i) => _frame(i));
    const duration = Duration(seconds: 10);

    final syncMetrics = analytics.calculate(
      frames: frames,
      activeDuration: duration,
    );
    final asyncMetrics = await analytics.calculateAsync(
      frames: frames,
      activeDuration: duration,
    );

    expect(asyncMetrics.sampleCount, equals(syncMetrics.sampleCount));
    expect(asyncMetrics.estimatedSteps, equals(syncMetrics.estimatedSteps));
    expect(
      asyncMetrics.cadenceStepsPerMinute,
      equals(syncMetrics.cadenceStepsPerMinute),
    );
    expect(asyncMetrics.qualityFlags, equals(syncMetrics.qualityFlags));
    expect(
      asyncMetrics.regionalLoadIndices,
      equals(syncMetrics.regionalLoadIndices),
    );
    expect(asyncMetrics.averageByZone, equals(syncMetrics.averageByZone));
    expect(asyncMetrics.minimumByZone, equals(syncMetrics.minimumByZone));
    expect(asyncMetrics.maximumByZone, equals(syncMetrics.maximumByZone));
    expect(
      asyncMetrics.gaitAnalysis.estimatedCadenceSpm,
      equals(syncMetrics.gaitAnalysis.estimatedCadenceSpm),
    );
    expect(
      asyncMetrics.gaitAnalysis.qualityIssues,
      equals(syncMetrics.gaitAnalysis.qualityIssues),
    );
  });
}

SensorFrame _frame(int sequence) => SensorFrame(
  timestamp: DateTime(
    2026,
    10,
    16,
    10,
  ).add(Duration(milliseconds: sequence * 100)),
  sequence: sequence,
  loads: List<double>.filled(8, 10 + sequence.toDouble()),
);

class _ManualSensorDataSource implements SensorDataSource {
  final StreamController<SensorFrame> _controller =
      StreamController<SensorFrame>.broadcast(sync: true);
  SensorStreamStatus _status = SensorStreamStatus.idle;

  @override
  Stream<SensorFrame> get frames => _controller.stream;

  @override
  SensorStreamStatus get status => _status;

  @override
  bool get isSimulated => true;

  void emit(SensorFrame frame) => _controller.add(frame);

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
    _status = SensorStreamStatus.idle;
  }

  @override
  Future<void> dispose() => _controller.close();
}

class _DrainingSimulator extends SimulatedSensorDataSource {
  _DrainingSimulator()
    : super(
        useBackgroundIsolate: false,
        sampleInterval: const Duration(hours: 1),
      );

  final _stream = StreamController<SensorFrame>.broadcast(sync: true);

  @override
  Stream<SensorFrame> get frames => _stream.stream;

  void emit(SensorFrame frame) => _stream.add(frame);

  @override
  Future<void> stop() async {
    if (status == SensorStreamStatus.streaming) {
      await Future<void>.value();
      emit(_frame(1));
    }
    await super.stop();
  }

  @override
  Future<void> dispose() async {
    await super.dispose();
    await _stream.close();
  }
}
