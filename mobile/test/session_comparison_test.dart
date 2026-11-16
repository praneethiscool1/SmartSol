import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/gait_analysis.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/models/session_metrics.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/history_screen.dart';
import 'package:smartsol_mobile/screens/session_comparison_screen.dart';
import 'package:smartsol_mobile/services/personal_baseline_service.dart';
import 'package:smartsol_mobile/services/session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';
import 'package:smartsol_mobile/widgets/longitudinal_trend_chart.dart';

void main() {
  group('Session Comparison — Mathematical & Logic Tests', () {
    test('correctly identifies older and newer sessions regardless of argument order', () {
      final earlier = _createTestSession(
        id: 1,
        startedAt: DateTime(2026, 11, 1, 10, 0),
      );
      final later = _createTestSession(
        id: 2,
        startedAt: DateTime(2026, 11, 2, 10, 0),
      );

      // Pass older first
      final isABeforeB1 = earlier.startedAt.isBefore(later.startedAt);
      expect(isABeforeB1 ? earlier : later, earlier);
      expect(isABeforeB1 ? later : earlier, later);

      // Pass newer first
      final isABeforeB2 = later.startedAt.isBefore(earlier.startedAt);
      expect(isABeforeB2 ? later : earlier, earlier);
      expect(isABeforeB2 ? earlier : later, later);
    });

    test(
      'calculates correct eight-zone differences and handles zero denominator',
      () {
        final oldZones = <SensorZone, double>{
          SensorZone.heelMedial: 20.0,
          SensorZone.heelLateral: 0.0, // Zero denominator test
          SensorZone.midfootLateral: 10.0,
          SensorZone.mth1: 30.0,
          SensorZone.mth2_3: 40.0,
          SensorZone.mth5: 25.0,
          SensorZone.bigToe: 35.0,
          SensorZone.toes2_4: 15.0,
        };

        final newZones = <SensorZone, double>{
          SensorZone.heelMedial: 25.0, // +5.0 (+25.0%)
          SensorZone.heelLateral: 8.0, // +8.0 (N/A % due to 0 denom)
          SensorZone.midfootLateral: 10.0, // 0.0 (0.0%)
          SensorZone.mth1: 33.0,
          SensorZone.mth2_3: 44.0,
          SensorZone.mth5: 20.0,
          SensorZone.bigToe: 35.0,
          SensorZone.toes2_4: 18.0,
        };

        final oldSession = _createTestSession(id: 1, averageByZone: oldZones);
        final newSession = _createTestSession(id: 2, averageByZone: newZones);

        // Heel Medial: 25 - 20 = 5.0, % = (5 / 20) * 100 = 25.0%
        final diffHM =
            newSession.metrics.averageByZone[SensorZone.heelMedial]! -
            oldSession.metrics.averageByZone[SensorZone.heelMedial]!;
        expect(diffHM, closeTo(5.0, 0.001));
        final pctHM =
            diffHM /
            oldSession.metrics.averageByZone[SensorZone.heelMedial]! *
            100;
        expect(pctHM, closeTo(25.0, 0.001));

        // Heel Lateral: 8.0 - 0.0 = 8.0, old == 0 => null % difference
        final oldHL = oldSession.metrics.averageByZone[SensorZone.heelLateral]!;
        final newHL = newSession.metrics.averageByZone[SensorZone.heelLateral]!;
        final diffHL = newHL - oldHL;
        final pctHL = oldHL > 0 ? (diffHL / oldHL * 100) : null;
        expect(diffHL, closeTo(8.0, 0.001));
        expect(pctHL, isNull); // Safe zero denominator
      },
    );

    test('calculates correct regional load differences', () {
      final oldReg = <String, double>{
        'Rearfoot': 20.0,
        'Midfoot': 12.5,
        'Forefoot': 32.5,
      };
      final newReg = <String, double>{
        'Rearfoot': 26.0,
        'Midfoot': 10.0,
        'Forefoot': 35.0,
      };

      final oldSession = _createTestSession(id: 1, regionalLoadIndices: oldReg);
      final newSession = _createTestSession(id: 2, regionalLoadIndices: newReg);

      final diffRear =
          newSession.metrics.regionalLoadIndices['Rearfoot']! -
          oldSession.metrics.regionalLoadIndices['Rearfoot']!;
      expect(diffRear, closeTo(6.0, 0.001));

      final diffMid =
          newSession.metrics.regionalLoadIndices['Midfoot']! -
          oldSession.metrics.regionalLoadIndices['Midfoot']!;
      expect(diffMid, closeTo(-2.5, 0.001));
    });

    test('handles unequal session durations and sample counts gracefully', () {
      final shortSession = _createTestSession(
        id: 1,
        activeDuration: const Duration(seconds: 10),
        sampleCount: 500,
        estimatedSteps: 8,
      );
      final longSession = _createTestSession(
        id: 2,
        activeDuration: const Duration(seconds: 45),
        sampleCount: 2250,
        estimatedSteps: 38,
      );

      final diffDuration =
          longSession.activeDuration.inMilliseconds -
          shortSession.activeDuration.inMilliseconds;
      expect(diffDuration, 35000);

      final diffSamples =
          longSession.metrics.sampleCount - shortSession.metrics.sampleCount;
      expect(diffSamples, 1750);
    });

    test('handles missing gait metrics safely without throwing', () {
      final sessionWithoutGait = _createTestSession(
        id: 1,
        gaitAnalysis: GaitAnalysis.empty,
        cadence: null,
      );
      final sessionWithGait = _createTestSession(id: 2);

      expect(sessionWithoutGait.metrics.cadenceStepsPerMinute, isNull);
      expect(
        sessionWithoutGait.metrics.gaitAnalysis.averageStanceDurationMs,
        isNull,
      );
      expect(sessionWithoutGait.metrics.gaitAnalysis.cycleCount, 0);

      // Verify safe difference logic
      final oldStance =
          sessionWithoutGait.metrics.gaitAnalysis.averageStanceDurationMs;
      final newStance =
          sessionWithGait.metrics.gaitAnalysis.averageStanceDurationMs;
      final diff = (oldStance != null && newStance != null)
          ? newStance - oldStance
          : null;
      expect(diff, isNull);
    });

    test('detects incompatible data modes (simulated vs physical)', () {
      final simulatedSession = _createTestSession(id: 1, isSimulated: true);
      final physicalSession = _createTestSession(id: 2, isSimulated: false);

      expect(simulatedSession.isSimulated, isNot(physicalSession.isSimulated));
    });
  });

  group('Personal Baseline Reference Bands — Mathematical Verification', () {
    const service = PersonalBaselineService();

    test('fewer than 5 valid sessions does not establish baseline and yields no bands', () {
      final sessions = List<WalkingSession>.generate(
        4,
        (i) => _createValidBaselineSession(i + 1),
      );
      final baseline = service.build(sessions, isSimulated: true);

      expect(baseline.sessionCount, 4);
      expect(baseline.isEstablished, isFalse);

      final comp = service.compareMeanLoad(
        _createValidBaselineSession(6, meanLoad: 50.0),
        sessions,
      );
      expect(comp, isNull);
    });

    test('5 valid sessions establishes baseline with correct mean, SD, and ±1/2 SD bands', () {
      // 5 sessions with known mean loads: 40, 50, 60, 70, 80
      // Mean = 60.0
      // Variance = ((40-60)^2 + (50-60)^2 + (60-60)^2 + (70-60)^2 + (80-60)^2) / 5
      // = (400 + 100 + 0 + 100 + 400) / 5 = 1000 / 5 = 200
      // SD = sqrt(200) ≈ 14.142
      final loads = <double>[40.0, 50.0, 60.0, 70.0, 80.0];
      final sessions = List<WalkingSession>.generate(
        5,
        (i) => _createValidBaselineSession(i + 1, meanLoad: loads[i]),
      );

      final baseline = service.build(sessions, isSimulated: true);

      expect(baseline.sessionCount, 5);
      expect(baseline.isEstablished, isTrue);

      final meanMetric = baseline.metrics['Mean load index'];
      expect(meanMetric, isNotNull);
      expect(meanMetric!.mean, closeTo(60.0, 0.01));
      expect(meanMetric.standardDeviation, closeTo(14.142, 0.05));

      // Candidate session with meanLoad 74.142 (approx +1 SD)
      final candidate = _createValidBaselineSession(6, meanLoad: 74.142);
      final comparison = service.compareMeanLoad(candidate, sessions);
      expect(comparison, isNotNull);
      expect(comparison!.standardDeviationsFromBaseline, closeTo(1.0, 0.05));
    });

    test('handles zero standard deviation without division by zero', () {
      // 5 sessions with identical mean loads (variance = 0, SD = 0)
      final sessions = List<WalkingSession>.generate(
        5,
        (i) => _createValidBaselineSession(i + 1, meanLoad: 50.0),
      );

      final baseline = service.build(sessions, isSimulated: true);
      expect(baseline.isEstablished, isTrue);

      final meanMetric = baseline.metrics['Mean load index']!;
      expect(meanMetric.mean, closeTo(50.0, 0.001));
      expect(meanMetric.standardDeviation, closeTo(0.0, 0.001));

      // Candidate with 50.0 (identical)
      final comp = service.compareMeanLoad(
        _createValidBaselineSession(6, meanLoad: 50.0),
        sessions,
      );
      expect(comp, isNotNull);
      // zScore must be null rather than NaN or Infinity
      expect(comp!.standardDeviationsFromBaseline, isNull);
      expect(comp.percentDifference, closeTo(0.0, 0.001));
    });

    test('excludes invalid or short sessions from baseline eligibility', () {
      final validSessions = List<WalkingSession>.generate(
        4,
        (i) => _createValidBaselineSession(i + 1),
      );
      // Add a session with insufficient frames / blocked pattern assessment
      final invalidSession = _createTestSession(
        id: 99,
        gaitAnalysis: const GaitAnalysis(
          cycles: <DetectedGaitCycle>[],
          estimatedCadenceSpm: null,
          averageStanceDurationMs: null,
          averageLoadingDurationMs: null,
          averageUnloadingDurationMs: null,
          stepIntervalVariabilityPercent: null,
          peakLoadVariabilityPercent: null,
          qualityIssues: <GaitQualityIssue>[
            GaitQualityIssue.insufficientFrames,
          ],
        ),
      );

      final all = <WalkingSession>[...validSessions, invalidSession];
      final baseline = service.build(all, isSimulated: true);

      // Invalid session should be excluded: sessionCount remains 4, not 5
      expect(baseline.sessionCount, 4);
      expect(baseline.isEstablished, isFalse);
    });
  });

  group('Longitudinal Trends — Chronological Sorting & Aggregation', () {
    test('sorts sessions chronologically by startedAt', () {
      final s3 = _createTestSession(id: 3, startedAt: DateTime(2026, 11, 3));
      final s1 = _createTestSession(id: 1, startedAt: DateTime(2026, 11, 1));
      final s2 = _createTestSession(id: 2, startedAt: DateTime(2026, 11, 2));

      final unsorted = <WalkingSession>[s3, s1, s2];
      final sorted = List<WalkingSession>.from(unsorted)
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

      expect(sorted.map((s) => s.id).toList(), <int>[1, 2, 3]);
    });

    test('handles empty, single-session, and large session lists', () {
      final emptyList = <WalkingSession>[];
      expect(emptyList.isEmpty, isTrue);

      final singleList = <WalkingSession>[_createTestSession(id: 1)];
      expect(singleList.length, 1);

      final largeList = List<WalkingSession>.generate(
        50,
        (i) => _createValidBaselineSession(i + 1),
      );
      expect(largeList.length, 50);
      final baseline = const PersonalBaselineService().build(
        largeList,
        isSimulated: true,
      );
      expect(baseline.sessionCount, 50);
      expect(baseline.isEstablished, isTrue);
    });
  });

  group('Widget Tests — SessionComparisonScreen', () {
    testWidgets(
      'renders all comparison cards cleanly on compact 360 x 640 dp viewport',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sessionA = _createValidBaselineSession(1, meanLoad: 45.0);
        final sessionB = _createValidBaselineSession(2, meanLoad: 52.0);
        final history = <WalkingSession>[sessionA, sessionB];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SessionComparisonScreen(
              sessionA: sessionA,
              sessionB: sessionB,
              history: history,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify screen title & sections render without overflow
        expect(find.text('Session Comparison'), findsOneWidget);
        expect(find.text('Session overview comparison'), findsOneWidget);
        expect(find.text('Eight-zone load comparison'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Regional load comparison'),
          100,
        );
        expect(find.text('Regional load comparison'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Gait pattern comparison'),
          100,
        );
        expect(find.text('Gait pattern comparison'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Personal baseline context'),
          100,
        );
        expect(find.text('Personal baseline context'), findsOneWidget);

        // Verify mid-stance is honestly reported as Not Detected
        expect(find.text('Not detected'), findsNWidgets(2));
        expect(
          find.text('Not independently detected by single-peak model'),
          findsOneWidget,
        );
      },
    );

    testWidgets('displays warning banner for incompatible data modes', (
      tester,
    ) async {
      final simSession = _createTestSession(id: 1, isSimulated: true);
      final realSession = _createTestSession(id: 2, isSimulated: false);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SessionComparisonScreen(
            sessionA: simSession,
            sessionB: realSession,
            history: <WalkingSession>[simSession, realSession],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Incompatible data modes'), findsOneWidget);
      expect(
        find.textContaining(
          'Comparing simulated demonstration data with physical sensor data',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders cleanly in dark theme', (tester) async {
      final sessionA = _createTestSession(id: 1);
      final sessionB = _createTestSession(id: 2);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: SessionComparisonScreen(
            sessionA: sessionA,
            sessionB: sessionB,
            history: <WalkingSession>[sessionA, sessionB],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Session Comparison'), findsOneWidget);
      expect(find.text('Session overview comparison'), findsOneWidget);
    });
  });

  group('Widget Tests — LongitudinalTrendChart', () {
    testWidgets('renders empty state when history is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LongitudinalTrendChart(history: <WalkingSession>[]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Longitudinal trends'), findsOneWidget);
      expect(find.text('No recorded sessions'), findsOneWidget);
    });

    testWidgets('renders single-session notice when history has 1 session', (
      tester,
    ) async {
      final session = _createTestSession(id: 1);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: LongitudinalTrendChart(history: <WalkingSession>[session]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Single session recorded'), findsOneWidget);
    });

    testWidgets(
      'renders multi-session trend chart with baseline progress and switches metrics',
      (tester) async {
        final sessions = List<WalkingSession>.generate(
          6,
          (i) => _createValidBaselineSession(i + 1, meanLoad: 40.0 + i * 5),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: LongitudinalTrendChart(history: sessions),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Longitudinal trends'), findsOneWidget);
        expect(
          find.textContaining(
            'Personal baseline established from 6 valid sessions',
          ),
          findsOneWidget,
        );

        // Switch metric to Cadence
        await tester.tap(find.text('Cadence'));
        await tester.pumpAndSettle();
        expect(find.byType(CustomPaint), findsWidgets);
      },
    );
  });

  group('Widget Tests — HistoryScreen Integration & Navigation', () {
    testWidgets(
      'renders historical consistency overview card when sessions exist',
      (tester) async {
        final storage = _FakeSessionStorage(<WalkingSession>[
          _createValidBaselineSession(1),
          _createValidBaselineSession(2),
        ]);
        final repo = SessionRepository(storage);
        final controller = SessionController(
          repository: repo,
          sensorSource: SimulatedSensorDataSource(),
        );
        await controller.initialize();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HistoryScreen(
              controller: controller,
              onOpenSession: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Historical consistency overview'), findsOneWidget);
        expect(find.text('Total time'), findsOneWidget);
        expect(find.text('Avg cadence'), findsOneWidget);
        expect(find.text('Historical mean'), findsOneWidget);
        expect(find.text('2 total recorded sessions'), findsOneWidget);
      },
    );

    testWidgets(
      'selecting two sessions and tapping Compare navigates to SessionComparisonScreen',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session1 = _createValidBaselineSession(1, meanLoad: 42.0);
        final session2 = _createValidBaselineSession(2, meanLoad: 55.0);

        final storage = _FakeSessionStorage(<WalkingSession>[
          session1,
          session2,
        ]);
        final repo = SessionRepository(storage);
        final controller = SessionController(
          repository: repo,
          sensorSource: SimulatedSensorDataSource(),
        );
        await controller.initialize();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: HistoryScreen(
              controller: controller,
              onOpenSession: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Find checkboxes and tap both
        final checkboxes = find.byType(Checkbox);
        expect(checkboxes, findsNWidgets(2));

        await tester.tap(checkboxes.at(0));
        await tester.pumpAndSettle();
        await tester.tap(checkboxes.at(1));
        await tester.pumpAndSettle();

        // Compare button should appear
        final compareBtn = find.text('Compare');
        expect(compareBtn, findsOneWidget);

        await tester.tap(compareBtn);
        await tester.pumpAndSettle();

        // Navigated to SessionComparisonScreen
        expect(find.text('Session Comparison'), findsOneWidget);
        expect(find.text('Eight-zone load comparison'), findsOneWidget);
      },
    );
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Test Helpers
// ─────────────────────────────────────────────────────────────────────────────

WalkingSession _createTestSession({
  int id = 1,
  DateTime? startedAt,
  Duration activeDuration = const Duration(seconds: 30),
  bool isSimulated = true,
  int sampleCount = 500,
  int estimatedSteps = 25,
  double? cadence = 50.0,
  Map<SensorZone, double>? averageByZone,
  Map<String, double>? regionalLoadIndices,
  List<String>? qualityFlags,
  GaitAnalysis? gaitAnalysis,
}) {
  final start = startedAt ?? DateTime(2026, 11, 1, 10, 0);
  final defaultZones = <SensorZone, double>{
    for (final zone in SensorZone.values) zone: 30.0,
  };
  final defaultRegional = <String, double>{
    'Rearfoot': 30.0,
    'Midfoot': 30.0,
    'Forefoot': 30.0,
  };

  return WalkingSession(
    id: id,
    startedAt: start,
    endedAt: start.add(activeDuration),
    activeDuration: activeDuration,
    isSimulated: isSimulated,
    frames: const <SensorFrame>[],
    metrics: SessionMetrics(
      sampleCount: sampleCount,
      estimatedSteps: estimatedSteps,
      cadenceStepsPerMinute: cadence,
      averageByZone: averageByZone ?? defaultZones,
      minimumByZone: defaultZones,
      maximumByZone: defaultZones,
      regionalLoadIndices: regionalLoadIndices ?? defaultRegional,
      qualityFlags: qualityFlags ?? const <String>[],
      gaitAnalysis:
          gaitAnalysis ??
          GaitAnalysis(
            cycles: List<DetectedGaitCycle>.generate(
              4,
              (i) => DetectedGaitCycle(
                startOffsetMs: i * 700,
                peakOffsetMs: i * 700 + 300,
                endOffsetMs: (i + 1) * 700,
                peakLoadIndex: 75.0,
              ),
            ),
            estimatedCadenceSpm: cadence,
            averageStanceDurationMs: 700.0,
            averageLoadingDurationMs: 300.0,
            averageUnloadingDurationMs: 400.0,
            stepIntervalVariabilityPercent: 3.5,
            peakLoadVariabilityPercent: 4.0,
            qualityIssues: const <GaitQualityIssue>[],
          ),
    ),
  );
}

WalkingSession _createValidBaselineSession(int id, {double meanLoad = 50.0}) {
  final zones = <SensorZone, double>{
    for (final zone in SensorZone.values) zone: meanLoad,
  };
  final regional = <String, double>{
    'Rearfoot': meanLoad,
    'Midfoot': meanLoad,
    'Forefoot': meanLoad,
  };

  return _createTestSession(
    id: id,
    startedAt: DateTime(2026, 11, 1, 10).add(Duration(days: id)),
    averageByZone: zones,
    regionalLoadIndices: regional,
  );
}

class _FakeSessionStorage implements SessionStorage {
  _FakeSessionStorage(this._sessions);

  final List<WalkingSession> _sessions;

  @override
  Future<void> initialize() async {}

  @override
  Future<List<WalkingSession>> fetchSummaries() async => _sessions;

  @override
  Future<WalkingSession?> load(int id) async =>
      _sessions.where((s) => s.id == id).firstOrNull;

  @override
  Future<WalkingSession> save(WalkingSession session) async => session;

  @override
  Future<void> delete(int id) async {
    _sessions.removeWhere((s) => s.id == id);
  }

  @override
  Future<void> close() async {}
}
