import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/gait_analysis.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/cycle_profile_service.dart';
import 'package:smartsol_mobile/services/demo_sensor_data_source.dart';
import 'package:smartsol_mobile/services/firmware_csv_decoder.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/recording_draft_store.dart';
import 'package:smartsol_mobile/services/sensor_data_source.dart';
import 'package:smartsol_mobile/services/session_export_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/screens/readiness_screen.dart';
import 'package:smartsol_mobile/screens/recording_setup_screen.dart';
import 'package:smartsol_mobile/widgets/cycle_overlay_card.dart';

import 'support/session_fixture.dart';

String packet(int ms, int seq, {int value = 100}) =>
    '$ms,$seq,${List.filled(8, value).join(',')},0x01,0x80\n';
SensorFrame frame(int ms, int seq, [double value = 20]) => SensorFrame(
  timestamp: DateTime(2026).add(Duration(milliseconds: ms)),
  sequence: seq,
  loads: List.filled(8, value),
);

void main() {
  test(
    'decoder reassembles split lines, preserves raw ADC and recognizes masks',
    () {
      final decoder = FirmwareCsvDecoder();
      final text = packet(0, 0, value: 4095);
      expect(decoder.addChunk(text.substring(0, 13)), isEmpty);
      final packets = decoder.addChunk(text.substring(13));
      expect(packets.single.adc, List.filled(8, 4095));
      expect(packets.single.nearRailMask, 1);
      expect(packets.single.staticMask, 128);
    },
  );
  test('decoder counts missing, duplicate, invalid and oversized packets', () {
    final decoder = FirmwareCsvDecoder();
    decoder.addChunk(
      '${packet(0, 0)}${packet(40, 2)}${packet(40, 2)}${packet(60, 3, value: 4096)}${'x' * 600}\n',
    );
    expect(decoder.acceptedPackets, 2);
    expect(decoder.missingPackets, 1);
    expect(decoder.rejectedLines, 3);
    expect(decoder.addChunk(packet(80, 4)), hasLength(1));
  });
  test(
    'decoder supports uint32 rollover without treating a reset as ordered',
    () {
      final decoder = FirmwareCsvDecoder();
      decoder.addChunk(packet(0xfffffff0, 0xffffffff));
      expect(decoder.addChunk(packet(4, 0)), hasLength(1));
      expect(decoder.missingPackets, 0);
      expect(decoder.addChunk(packet(0, 0)), isEmpty);
    },
  );
  test('cycle interpolation follows elapsed time, not array position', () {
    final frames = [frame(0, 0, 0), frame(20, 1, 20), frame(100, 2, 100)];
    const cycle = DetectedGaitCycle(
      startOffsetMs: 0,
      peakOffsetMs: 20,
      endOffsetMs: 100,
      peakLoadIndex: 100,
    );
    final result = const CycleProfileService().build(frames, [
      cycle,
    ], points: 3);
    expect(result.profiles.single.values, [0, 50, 100]);
    expect(result.mean, isNull);
  });
  test('cycle profiles reject gaps and require three cycles for spread', () {
    const cycle = DetectedGaitCycle(
      startOffsetMs: 0,
      peakOffsetMs: 20,
      endOffsetMs: 100,
      peakLoadIndex: 100,
    );
    final frames = [frame(0, 0, 0), frame(20, 1, 20), frame(100, 2, 100)];
    final service = const CycleProfileService();
    expect(
      service.build(frames, [cycle], maximumGapMs: 30).rejected,
      isNotEmpty,
    );
    final result = service.build(frames, [cycle, cycle, cycle], points: 3);
    expect(result.mean, [0, 50, 100]);
    expect(result.deviation, [0, 0, 0]);
    expect(service.build([], [cycle]).profiles, isEmpty);
  });
  test(
    'synthetic fault scenarios retain provenance and fail baseline quality',
    () {
      final frames = List.generate(
        500,
        (i) => DemoSensorDataSource.transform(
          SimulatedSensorDataSource.calculateWaveformFrame(
            Duration(milliseconds: i * 20),
            timestamp: DateTime(2026).add(Duration(milliseconds: i * 20)),
            sequence: i,
          ),
          DemoScenario.saturation,
        ),
      );
      final metrics = const AnalyticsService().calculate(
        frames: frames,
        activeDuration: const Duration(seconds: 10),
      );
      expect(frames.every((f) => f.isSimulated), isTrue);
      expect(
        metrics.gaitAnalysis.qualityIssues,
        contains(GaitQualityIssue.saturatedChannel),
      );
      expect(metrics.gaitAnalysis.isSuitableForPatternComparison, isFalse);
    },
  );
  test(
    'checkpoint preserves accepted frames; completed save removes draft',
    () async {
      final source = _Source();
      final store = _DraftStore();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: source,
        draftStore: store,
      );
      await controller.initialize();
      await controller.start();
      source.emit(frame(0, 0));
      source.emit(frame(20, 1));
      source.emit(frame(20, 1));
      source.emit(frame(40, 2, double.nan));
      await controller.checkpoint();
      expect(store.draft!.frames, hasLength(2));
      expect(controller.rejectedFrames, 2);
      final saved = await controller.stop();
      expect(saved!.frames, hasLength(2));
      expect(store.draft, isNull);
      controller.dispose();
    },
  );
  test(
    'interrupted draft saves once and cannot establish a baseline',
    () async {
      final session = simulatedSession();
      final store = _DraftStore()
        ..draft = RecordingDraft(
          startedAt: session.startedAt,
          activeDuration: session.activeDuration,
          isSimulated: true,
          frames: session.frames,
          context: const {'scenario': 'steady'},
        );
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: _Source(),
        draftStore: store,
      );
      await controller.initialize();
      expect(await controller.start(), isFalse);
      final saved = await controller.saveRecovery();
      expect(
        saved!.metrics.gaitAnalysis.isSuitableForPatternComparison,
        isFalse,
      );
      expect(saved.context['scenario'], 'steady');
      expect(store.draft, isNull);
      expect(await controller.saveRecovery(), isNull);
      controller.dispose();
    },
  );
  test('save failure retains a recoverable draft for retry', () async {
    final storage = _FailingStorage();
    final source = _Source();
    final draft = _DraftStore();
    final controller = SessionController(
      repository: SessionRepository(storage),
      sensorSource: source,
      draftStore: draft,
    );
    await controller.initialize();
    await controller.start();
    source.emit(frame(0, 0));
    expect(await controller.stop(), isNull);
    expect(controller.recoverableDraft, isNotNull);
    storage.fail = false;
    expect(await controller.saveRecovery(), isNotNull);
    expect(controller.history, hasLength(1));
    controller.dispose();
  });
  test(
    'old saved session prevents duplicate recovery despite timestamp precision',
    () async {
      final original = simulatedSession();
      final storage = InMemorySessionStorage();
      await storage.save(original);
      final draft = _DraftStore()
        ..draft = RecordingDraft(
          startedAt: original.startedAt.add(const Duration(microseconds: 123)),
          activeDuration: original.activeDuration,
          isSimulated: true,
          frames: original.frames,
        );
      final controller = SessionController(
        repository: SessionRepository(storage),
        sensorSource: _Source(),
        draftStore: draft,
      );
      await controller.initialize();
      expect(controller.recoverableDraft, isNull);
      expect(controller.history, hasLength(1));
      controller.dispose();
    },
  );
  test(
    'mobile export can provide an explicitly simulated Python fixture',
    () async {
      final output = Platform.environment['SMARTSOL_EXPORT_FIXTURE_DIR'];
      final json = const SessionExportService().buildJson(simulatedSession());
      expect(json, contains('"is_simulated": true'));
      if (output != null) {
        await Directory(output).create(recursive: true);
        await File('$output/mobile_simulated_export.json').writeAsString(json);
      }
    },
  );
  for (final dark in [false, true]) {
    testWidgets('new screens fit compact viewport, dark=$dark', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: _Source(),
      );
      await controller.initialize();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: RecordingSetupScreen(controller: controller),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      await tester.tap(find.byType(DropdownButtonFormField<DemoScenario>));
      await tester.pumpAndSettle();
      expect(find.text('Slow walking'), findsOneWidget);
      expect(find.text('More pressure at the front'), findsOneWidget);
      expect(find.text('Packet gaps'), findsNothing);
      expect(find.text('Saturated channel'), findsNothing);
      await tester.tap(find.text('Slow walking'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const ReadinessScreen(),
        ),
      );
      await tester.scrollUntilVisible(find.text('Run local packet check'), 300);
      await tester.ensureVisible(find.text('Run local packet check'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Run local packet check'));
      await tester.pump();
      expect(
        find.textContaining('3 accepted, 1 missing, 2 rejected'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      final session = simulatedSession();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CycleOverlayCard(
                frames: session.frames,
                cycles: session.metrics.gaitAnalysis.cycles,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
}

class _DraftStore implements RecordingDraftStore {
  RecordingDraft? draft;
  @override
  Future<RecordingDraft?> load() async => draft;
  @override
  Future<void> checkpoint(RecordingDraft value) async {
    draft = value;
  }

  @override
  Future<void> clear() async {
    draft = null;
  }

  @override
  Future<void> close() async {}
}

class _Source implements SensorDataSource {
  final stream = StreamController<SensorFrame>.broadcast(sync: true);
  @override
  Stream<SensorFrame> get frames => stream.stream;
  @override
  bool get isSimulated => true;
  @override
  SensorStreamStatus status = SensorStreamStatus.idle;
  void emit(SensorFrame frame) => stream.add(frame);
  @override
  Future<void> start() async {
    status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> pause() async {
    status = SensorStreamStatus.paused;
  }

  @override
  Future<void> resume() async {
    status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> stop() async {
    status = SensorStreamStatus.idle;
  }

  @override
  Future<void> dispose() async {
    await stream.close();
  }
}

class _FailingStorage extends InMemorySessionStorage {
  bool fail = true;
  @override
  Future<WalkingSession> save(WalkingSession session) async {
    if (fail) throw StateError('disk failure');
    return super.save(session);
  }
}
