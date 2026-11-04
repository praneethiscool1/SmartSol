import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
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
  });
}
