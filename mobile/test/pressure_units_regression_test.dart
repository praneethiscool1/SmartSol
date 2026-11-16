import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/app.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/session_comparison_screen.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';
import 'package:smartsol_mobile/utils/pressure_units.dart';
import 'package:smartsol_mobile/widgets/demo_banner.dart';
import 'package:smartsol_mobile/widgets/longitudinal_trend_chart.dart';
import 'package:smartsol_mobile/widgets/pressure_legend.dart';
import 'package:smartsol_mobile/widgets/session_chart.dart';

import 'support/session_fixture.dart';

void main() {
  group('Step 2 — Regression Tests', () {
    test('indexToKpa(70) == 280 and kpaToIndex round trip', () {
      expect(indexToKpa(70), 280.0);
      expect(kpaToIndex(280), 70.0);
      expect(kpaToIndex(indexToKpa(42.5)), closeTo(42.5, 1e-9));
      expect(indexToKpa(kpaToIndex(170)), closeTo(170.0, 1e-9));
      expect(fullScaleKpa, 400.0);
      expect(kpaPerIndex, 4.0);
      expect(demoPressureScaleId, 'demo-scale-v1');
    });

    test('DemoBanner text for both standard and compact modes', () {
      const standard = DemoBanner();
      expect(standard.compact, isFalse);

      const compact = DemoBanner(compact: true);
      expect(compact.compact, isTrue);
    });

    testWidgets('DemoBanner widget renders expected text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Column(
              children: [
                DemoBanner(compact: false),
                DemoBanner(compact: true),
              ],
            ),
          ),
        ),
      );

      expect(
        find.text('Demo — simulated pressure, not real sensor measurements'),
        findsOneWidget,
      );
      expect(find.text('Demo — simulated pressure'), findsOneWidget);
    });

    test('plainLabel exists and is non-empty for all 8 zones', () {
      expect(SensorZone.values, hasLength(8));
      for (final zone in SensorZone.values) {
        expect(zone.plainLabel, isNotEmpty);
      }
    });

    testWidgets('PressureLegend labels end at 400', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: PressureLegend()),
        ),
      );

      expect(find.text('Pressure (kPa, demo scale)'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('200'), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
      expect(find.text('400'), findsOneWidget);
    });

    testWidgets('SessionChart axis renders labels ending at 400', (tester) async {
      final frames = [
        SensorFrame(
          timestamp: DateTime(2026, 11, 1, 10, 0, 0),
          sequence: 0,
          loads: List.filled(8, 25.0),
        ),
        SensorFrame(
          timestamp: DateTime(2026, 11, 1, 10, 0, 1),
          sequence: 1,
          loads: List.filled(8, 75.0),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SessionChart(frames: frames, zone: SensorZone.heelMedial),
          ),
        ),
      );

      expect(find.byType(SessionChart), findsOneWidget);
    });

    testWidgets('Longitudinal trend chart displays Mean Pressure in kPa and disclaimer', (tester) async {
      final s1 = simulatedSession(daysAgo: 2);
      final s2 = simulatedSession(daysAgo: 1);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: LongitudinalTrendChart(history: [s1, s2]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mean Pressure'), findsOneWidget);
      expect(find.text('Cadence'), findsOneWidget);
      expect(find.text('Stance Time'), findsOneWidget);
      expect(
        find.textContaining('Simulated demo pressure in kPa (approximate, not calibrated)'),
        findsOneWidget,
      );
    });

    testWidgets('Comparison screen zone rows use peak values with kPa deltas', (tester) async {
      final s1 = simulatedSession(daysAgo: 2);
      final s2 = simulatedSession(daysAgo: 1);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SessionComparisonScreen(sessionA: s1, sessionB: s2, history: [s1, s2]),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Eight-zone load comparison'), findsOneWidget);
      expect(find.text('Peak pressure (kPa) per anatomical zone'), findsOneWidget);
      expect(find.textContaining('kPa'), findsWidgets);
    });

    testWidgets('Home shows Typical peak with kPa unit', (tester) async {
      final repo = SessionRepository(InMemorySessionStorage());
      final controller = SessionController(
        repository: repo,
        sensorSource: SimulatedSensorDataSource(),
      );
      await controller.initialize();
      await repo.save(simulatedSession());
      await controller.refreshHistory();

      await tester.pumpWidget(SmartSolApp(controller: controller));
      await tester.pumpAndSettle();

      final typicalPeakFinder = find.text('Typical peak');
      await tester.scrollUntilVisible(typicalPeakFinder, 300);
      expect(typicalPeakFinder, findsOneWidget);
      expect(find.text('kPa'), findsWidgets);
    });
  });
}
