import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/models/session_metrics.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/insight_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  test('analytics and insights preserve simulated-data limitations', () {
    final source = SimulatedSensorDataSource();
    final startedAt = DateTime(2026, 10, 16, 10);
    final frames = List<SensorFrame>.generate(35, (index) {
      final sample = source.frameAt(
        Duration(milliseconds: index * 100),
        sequence: index,
      );
      return SensorFrame(
        timestamp: startedAt.add(Duration(milliseconds: index * 100)),
        sequence: index,
        loads: sample.loads,
      );
    });

    final metrics = const AnalyticsService().calculate(
      frames: frames,
      activeDuration: const Duration(milliseconds: 3500),
    );
    final insights = const InsightService().build(metrics);

    expect(metrics.sampleCount, 35);
    expect(metrics.averageByZone, hasLength(SensorZone.values.length));
    expect(
      metrics.regionalLoadIndices.keys,
      containsAll(<String>['Rearfoot', 'Midfoot', 'Forefoot']),
    );
    expect(metrics.estimatedSteps, greaterThan(0));
    expect(metrics.cadenceStepsPerMinute, isNotNull);
    expect(
      insights.any((insight) => insight.caution),
      isTrue,
      reason: 'The app must continue to state that this is simulated data.',
    );

    // Verify consolidated single card behavior
    final limitationCards = insights.where(
      (insight) => insight.title == 'Data & engineering limitations',
    );
    expect(
      limitationCards.length,
      1,
      reason: 'Multiple simulation/calibration flags must consolidate into one clean card.',
    );

    final limitation = limitationCards.first;
    expect(
      limitation.message,
      contains(
        'Readings are simulated demo pressures shown in approximate kPa (100 index points = 400 kPa).',
      ),
    );
    expect(
      limitation.message,
      contains('They are not calibrated sensor measurements.'),
    );
    expect(
      limitation.message,
      contains(
        'Data is for demonstration and engineering development, not clinical diagnosis.',
      ),
    );
  });

  test('preserves distinct non-generic quality flags alongside consolidated disclaimer', () {
    const service = InsightService();
    final source = SimulatedSensorDataSource();
    final startedAt = DateTime(2026, 10, 16, 10);
    final frames = List<SensorFrame>.generate(10, (index) {
      final sample = source.frameAt(
        Duration(milliseconds: index * 20),
        sequence: index,
      );
      return SensorFrame(
        timestamp: startedAt.add(Duration(milliseconds: index * 20)),
        sequence: index,
        loads: sample.loads,
      );
    });

    final baseMetrics = const AnalyticsService().calculate(
      frames: frames,
      activeDuration: const Duration(milliseconds: 200),
    );

    // Inject controlled quality flags including generic and recording-specific ones
    final customMetrics = SessionMetrics(
      sampleCount: baseMetrics.sampleCount,
      estimatedSteps: baseMetrics.estimatedSteps,
      cadenceStepsPerMinute: baseMetrics.cadenceStepsPerMinute,
      averageByZone: baseMetrics.averageByZone,
      minimumByZone: baseMetrics.minimumByZone,
      maximumByZone: baseMetrics.maximumByZone,
      regionalLoadIndices: baseMetrics.regionalLoadIndices,
      gaitAnalysis: baseMetrics.gaitAnalysis,
      qualityFlags: const <String>[
        'Simulated normalized indices (0-100)',
        'Values are normalized indices; calibrated pressure units are unavailable.',
        'Derived from simulated data; not real sensor measurements.',
        'Sampling interval anomaly detected',
      ],
    );

    final insights = service.build(customMetrics);

    // Check that we have both the consolidated limitation AND the recording-specific flag
    expect(
      insights.where((i) => i.title == 'Data & engineering limitations').length,
      1,
    );
    expect(
      insights.where((i) => i.title == 'Recording quality flag').length,
      1,
    );
    expect(
      insights.firstWhere((i) => i.title == 'Recording quality flag').message,
      'Sampling interval anomaly detected',
    );
  });
}
