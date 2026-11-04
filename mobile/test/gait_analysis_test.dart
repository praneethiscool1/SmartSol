import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/gait_analysis.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  test(
    'detects repeatable normalized loading cycles in a long demo recording',
    () {
      final frames = _simulatedFrames(85);
      final metrics = const AnalyticsService().calculate(
        frames: frames,
        activeDuration: const Duration(milliseconds: 8500),
      );

      expect(metrics.gaitAnalysis.cycleCount, greaterThanOrEqualTo(3));
      expect(metrics.gaitAnalysis.estimatedCadenceSpm, isNotNull);
      expect(metrics.gaitAnalysis.averageStanceDurationMs, greaterThan(0));
      expect(metrics.gaitAnalysis.isSuitableForPatternComparison, isTrue);
      expect(
        metrics.gaitAnalysis.qualityIssues,
        contains(GaitQualityIssue.simulatedData),
      );
      expect(
        metrics.gaitAnalysis.qualityIssues,
        contains(GaitQualityIssue.calibrationUnavailable),
      );
    },
  );

  test('refuses a pattern assessment when timestamps are invalid', () {
    final frames = _simulatedFrames(40);
    final invalid = <SensorFrame>[
      frames.first,
      frames.first,
      ...frames.skip(2),
    ];
    final metrics = const AnalyticsService().calculate(
      frames: invalid,
      activeDuration: const Duration(seconds: 6),
    );

    expect(
      metrics.gaitAnalysis.qualityIssues,
      contains(GaitQualityIssue.invalidTimestamps),
    );
    expect(metrics.gaitAnalysis.isSuitableForPatternComparison, isFalse);
  });
}

List<SensorFrame> _simulatedFrames(int count) {
  final source = SimulatedSensorDataSource();
  final startedAt = DateTime(2026, 11, 1, 10);
  return List<SensorFrame>.generate(count, (index) {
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
}
