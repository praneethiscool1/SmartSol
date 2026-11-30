import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/models/gait_analysis.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/models/session_metrics.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/session_summary_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/centre_of_load_service.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';
import 'package:smartsol_mobile/widgets/baseline_summary_card.dart';
import 'package:smartsol_mobile/widgets/foot_pressure_map.dart';
import 'package:smartsol_mobile/widgets/gait_phase_card.dart';
import 'package:smartsol_mobile/widgets/zone_distribution_card.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ───────────────────────────────────────────────────────────────────────────
  // 1. ZoneDistributionCard Tests
  // ───────────────────────────────────────────────────────────────────────────
  group('ZoneDistributionCard', () {
    testWidgets('shows all eight sensor zones in canonical order with values', (
      tester,
    ) async {
      final sampleAverages = <SensorZone, double>{
        SensorZone.heelMedial: 25.4,
        SensorZone.heelLateral: 30.1,
        SensorZone.midfootLateral: 12.3,
        SensorZone.mth1: 45.6,
        SensorZone.mth2_3: 40.0,
        SensorZone.mth5: 22.8,
        SensorZone.bigToe: 55.2,
        SensorZone.toes2_4: 18.9,
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ZoneDistributionCard(averageByZone: sampleAverages),
          ),
        ),
      );

      // Verify header and disclaimer
      expect(find.text('Eight-zone loading distribution'), findsOneWidget);
      expect(
        find.text('Simulated peak pressure per zone (kPa).'),
        findsOneWidget,
      );

      // Verify each canonical zone label is rendered
      for (final zone in SensorZone.values) {
        expect(find.text(zone.plainLabel), findsOneWidget);
      }

      // Verify formatted values in kPa (25.4 * 4 = 102 kPa, 55.2 * 4 = 221 kPa)
      expect(find.text('102 kPa'), findsOneWidget);
      expect(find.text('221 kPa'), findsOneWidget);
    });

    testWidgets('handles empty and incomplete zone maps safely', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: ZoneDistributionCard(averageByZone: <SensorZone, double>{}),
          ),
        ),
      );

      // Should default missing zones to 0.0 without throwing
      for (final zone in SensorZone.values) {
        expect(find.text(zone.plainLabel), findsOneWidget);
      }
      expect(find.text('0 kPa'), findsNWidgets(8));
    });

    testWidgets('zone distribution keeps the bars without another map', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ZoneDistributionCard(
                averageByZone: {SensorZone.heelMedial: 20},
              ),
            ),
          ),
        ),
      );
      expect(find.byType(FootPressureMap), findsNothing);
      expect(find.text('Map'), findsNothing);
      expect(find.text(SensorZone.heelMedial.label), findsOneWidget);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // 2. FootPressureMap Trajectory & Heatmap Overlay Tests
  // ───────────────────────────────────────────────────────────────────────────
  group('FootPressureMap Trajectory Overlay', () {
    testWidgets('renders direct loads and trajectory overlay without error', (
      tester,
    ) async {
      final points = <CentreOfLoadPoint>[
        CentreOfLoadPoint(
          x: 0.50,
          y: 0.82,
          timestamp: DateTime(2026, 11, 1, 10, 0, 0),
          sequence: 0,
          totalLoad: 60.0,
        ),
        CentreOfLoadPoint(
          x: 0.45,
          y: 0.50,
          timestamp: DateTime(2026, 11, 1, 10, 0, 0, 200),
          sequence: 1,
          totalLoad: 75.0,
        ),
        CentreOfLoadPoint(
          x: 0.55,
          y: 0.15,
          timestamp: DateTime(2026, 11, 1, 10, 0, 0, 500),
          sequence: 2,
          totalLoad: 50.0,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 300,
                child: FootPressureMap(
                  loads: const <double>[20, 20, 15, 30, 25, 10, 40, 15],
                  colTrajectory: points,
                  showTrajectory: true,
                  showHeatmap: true,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(FootPressureMap), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Foot silhouette with Estimated Centre of Load trajectory overlay',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders instantaneous CoL point', (tester) async {
      final point = CentreOfLoadPoint(
        x: 0.48,
        y: 0.60,
        timestamp: DateTime(2026, 11, 1, 10, 0, 0),
        sequence: 12,
        totalLoad: 80.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 300,
                child: FootPressureMap(
                  instantaneousCol: point,
                  showTrajectory: false,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(FootPressureMap), findsOneWidget);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // 3. GaitPhaseCard Tests
  // ───────────────────────────────────────────────────────────────────────────
  group('GaitPhaseCard', () {
    testWidgets(
      'aggregates valid cycles and displays durations and percentages',
      (tester) async {
        final cycles = <DetectedGaitCycle>[
          const DetectedGaitCycle(
            startOffsetMs: 0,
            peakOffsetMs: 300,
            endOffsetMs: 1000,
            peakLoadIndex: 85.0,
          ),
          const DetectedGaitCycle(
            startOffsetMs: 1200,
            peakOffsetMs: 1550,
            endOffsetMs: 2200,
            peakLoadIndex: 90.0,
          ),
        ];

        final analysis = GaitAnalysis(
          cycles: cycles,
          estimatedCadenceSpm: 105.0,
          averageStanceDurationMs: 1000.0,
          averageLoadingDurationMs: 325.0,
          averageUnloadingDurationMs: 675.0,
          stepIntervalVariabilityPercent: 4.5,
          peakLoadVariabilityPercent: 5.2,
          qualityIssues: <GaitQualityIssue>[],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: GaitPhaseCard(gaitAnalysis: analysis),
              ),
            ),
          ),
        );

        expect(find.text('Gait Phase Breakdown'), findsOneWidget);
        expect(
          find.text('Aggregated across 2 detected cycles'),
          findsOneWidget,
        );
        expect(find.text('Loading'), findsOneWidget);
        expect(find.text('Mid-stance'), findsNothing);
        expect(find.text('Unloading'), findsOneWidget);

        // Duration & percentage check: avg loading = (300 + 350)/2 = 325 ms
        expect(find.textContaining('325 ms'), findsOneWidget);

        // Cadence is retained; the two variability readings are hidden.
        expect(find.text('105 spm'), findsOneWidget);
        expect(find.text('Step rhythm var.'), findsNothing);
        expect(find.text('Peak load var.'), findsNothing);

        // Disclaimer
        expect(
          find.text(
            'Simulator-derived phase estimates based on rearfoot contact thresholds; not clinical gait measurements.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders clean empty state when zero cycles exist', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: GaitPhaseCard(gaitAnalysis: GaitAnalysis.empty),
            ),
          ),
        ),
      );

      expect(find.text('No complete gait cycles detected'), findsOneWidget);
      expect(
        find.textContaining(
          'At least 3 regular walking steps with sufficient rearfoot loading are required',
        ),
        findsOneWidget,
      );
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // 4. BaselineSummaryCard Tests
  // ───────────────────────────────────────────────────────────────────────────
  group('BaselineSummaryCard', () {
    testWidgets(
      'identifies the viewed demo and shows the other baseline counts',
      (tester) async {
        final current = simulatedSession(context: const {'scenario': 'slower'});
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: BaselineSummaryCard(
                  session: current,
                  history: [
                    current,
                    simulatedSession(daysAgo: 1).withId(2),
                    simulatedSession(daysAgo: 2).withId(3),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('Slow walking'), findsOneWidget);
        expect(find.text('1 of 5 valid sessions recorded'), findsOneWidget);
        expect(find.text('Other walking demos'), findsOneWidget);
        expect(find.text('Steady walking'), findsOneWidget);
        expect(find.text('2/5'), findsOneWidget);
        expect(find.text('More pressure at the front'), findsOneWidget);
        expect(find.text('0/5'), findsOneWidget);
      },
    );

    testWidgets('shows progress when fewer than 5 valid prior sessions exist', (
      tester,
    ) async {
      final currentSession = simulatedSession(frameCount: 85);
      final priorSessions = <WalkingSession>[
        simulatedSession(frameCount: 85, daysAgo: 2).withId(2),
        simulatedSession(frameCount: 85, daysAgo: 3).withId(3),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: BaselineSummaryCard(
              session: currentSession,
              history: priorSessions,
            ),
          ),
        ),
      );

      expect(find.text('Establishing Personal Baseline'), findsOneWidget);
      expect(find.text('2 of 5 valid sessions recorded'), findsOneWidget);
      expect(
        find.textContaining(
          'To build your baseline, record 3 more valid walking sessions',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'displays baseline deviation metrics once established (>= 5 sessions)',
      (tester) async {
        final currentSession = simulatedSession(frameCount: 85);
        final priorSessions = List<WalkingSession>.generate(
          6,
          (i) => simulatedSession(frameCount: 85, daysAgo: i + 1).withId(i + 2),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: BaselineSummaryCard(
                  session: currentSession,
                  history: priorSessions,
                ),
              ),
            ),
          ),
        );

        expect(find.text('Personal Baseline Reference'), findsOneWidget);
        expect(
          find.textContaining('Calculated from 6 prior valid sessions'),
          findsOneWidget,
        );
        expect(find.text('Session Mean Load'), findsOneWidget);
        expect(find.text('Baseline Mean'), findsOneWidget);
        expect(find.textContaining('Consistent with baseline'), findsOneWidget);
        expect(
          find.textContaining(
            'This is a personal reference, not a clinical norm or diagnosis.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  // ───────────────────────────────────────────────────────────────────────────
  // 5. SessionSummaryScreen Integration, Toggles & Viewport Responsiveness
  // ───────────────────────────────────────────────────────────────────────────
  group('SessionSummaryScreen Integration', () {
    late SessionRepository repository;
    late SessionController controller;
    late WalkingSession session;

    setUp(() async {
      final storage = InMemorySessionStorage();
      repository = SessionRepository(storage);
      controller = SessionController(
        repository: repository,
        sensorSource: SimulatedSensorDataSource(),
      );
      await controller.initialize();
      session = simulatedSession(frameCount: 85);
      await repository.save(session);
      await controller.refreshHistory();
    });

    testWidgets(
      'renders all 4 advanced analytics features and handles display toggle',
      (tester) async {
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

        // Feature 2: Centre-of-Load Visualization
        await tester.scrollUntilVisible(
          find.text('Plantar Load & CoL Tracking'),
          150,
        );
        expect(find.text('Plantar Load & CoL Tracking'), findsOneWidget);
        expect(find.text('Foot load map'), findsOneWidget);

        // Bring the toggle into view before interacting with it.
        await tester.scrollUntilVisible(find.text('Trajectory'), 100);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Trajectory'));
        await tester.pumpAndSettle();

        expect(find.text('Estimated load path'), findsOneWidget);
        expect(find.text('Heel contact (Start)'), findsOneWidget);
        expect(find.text('Toe-off (End)'), findsOneWidget);
        expect(
          find.textContaining(
            'Estimated from the eight sensor zones. Demonstrates simulated stance progression; not a clinically validated laboratory Centre of Pressure.',
          ),
          findsOneWidget,
        );

        // Scroll down to Feature 1: Eight-Zone Loading Distribution
        await tester.scrollUntilVisible(
          find.text('Eight-zone loading distribution'),
          200,
        );
        expect(find.text('Eight-zone loading distribution'), findsOneWidget);

        // Scroll down to Feature 3: Gait Phase Breakdown Card
        await tester.scrollUntilVisible(find.text('Gait Phase Breakdown'), 200);
        expect(find.text('Gait Phase Breakdown'), findsOneWidget);

        // Scroll down to Feature 4: Baseline Summary Card
        await tester.scrollUntilVisible(find.byType(BaselineSummaryCard), 200);
        expect(find.byType(BaselineSummaryCard), findsOneWidget);

        // Scroll down to Consolidated Data Notice
        await tester.scrollUntilVisible(
          find.text('Data Notice & Engineering Scope'),
          200,
        );
        expect(find.text('Data Notice & Engineering Scope'), findsOneWidget);
      },
    );

    testWidgets(
      'renders responsively on compact 360 x 640 dp viewport without overflow',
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
            home: SessionSummaryScreen(
              controller: controller,
              session: session,
              backend: _NoopGateway(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll down through entire list to verify zero layout overflow on compact screen
        final listFinder = find.byType(ListView);
        expect(listFinder, findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Data Notice & Engineering Scope'),
          200,
        );
        expect(find.text('Data Notice & Engineering Scope'), findsOneWidget);
      },
    );

    testWidgets('renders correctly in dark theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: SessionSummaryScreen(
            controller: controller,
            session: session,
            backend: _NoopGateway(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Session summary'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Plantar Load & CoL Tracking'),
        150,
      );
      expect(find.text('Plantar Load & CoL Tracking'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Eight-zone loading distribution'),
        200,
      );
      expect(find.text('Eight-zone loading distribution'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Gait Phase Breakdown'), 200);
      expect(find.text('Gait Phase Breakdown'), findsOneWidget);
    });

    testWidgets(
      'handles completely empty session gracefully without crashing',
      (tester) async {
        final emptySession = WalkingSession(
          id: 999,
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
            gaitAnalysis: GaitAnalysis.empty,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SessionSummaryScreen(
              controller: controller,
              session: emptySession,
              backend: _NoopGateway(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Session summary'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('No complete gait cycles detected'),
          200,
        );
        expect(find.text('No complete gait cycles detected'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('of 5 valid sessions recorded'),
          200,
        );
        expect(
          find.textContaining('of 5 valid sessions recorded'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows feedback when compare requested but no other sessions exist',
      (tester) async {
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

        final compareBtn = find.widgetWithText(
          OutlinedButton,
          'Compare session',
        );
        expect(compareBtn, findsOneWidget);

        await tester.tap(compareBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('No other recorded sessions available to compare.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'opens session picker and navigates to SessionComparisonScreen when another session exists',
      (tester) async {
        final session2 = WalkingSession(
          id: 2,
          startedAt: DateTime(2026, 11, 2, 10),
          endedAt: DateTime(2026, 11, 2, 10, 1),
          activeDuration: const Duration(seconds: 60),
          isSimulated: true,
          frames: const <SensorFrame>[],
          metrics: session.metrics,
        );
        await repository.save(session2);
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

        final compareIcon = find.byTooltip('Compare session');
        expect(compareIcon, findsOneWidget);
        await tester.tap(compareIcon);
        await tester.pumpAndSettle();

        expect(find.text('Select session to compare'), findsOneWidget);

        final listTile = find.byType(ListTile);
        expect(listTile, findsOneWidget);
        await tester.tap(listTile);
        await tester.pumpAndSettle();

        expect(find.text('Session Comparison'), findsOneWidget);
        expect(find.text('Eight-zone load comparison'), findsOneWidget);
      },
    );
  });
}
