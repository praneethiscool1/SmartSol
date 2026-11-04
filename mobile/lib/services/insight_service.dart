import '../models/personal_baseline.dart';
import '../models/session_metrics.dart';
import '../models/sensor_zone.dart';

class Insight {
  const Insight({
    required this.title,
    required this.message,
    this.caution = false,
  });

  final String title;
  final String message;
  final bool caution;
}

/// Converts already-calculated values into bounded, non-medical language.
class InsightService {
  const InsightService();

  List<Insight> build(
    SessionMetrics metrics, {
    BaselineComparison? baselineComparison,
  }) {
    final strongest = metrics.peakAverageZone;
    final insights = <Insight>[
      Insight(
        title: 'Demo session summary',
        message:
            '${metrics.estimatedSteps} estimated demo gait cycles were found across ${metrics.sampleCount} simulated frames.',
      ),
      Insight(
        title: 'Regional pattern',
        message:
            '${strongest.label} had the highest average normalized load index (${metrics.averageByZone[strongest]!.toStringAsFixed(1)} / 100).',
      ),
    ];

    if (metrics.cadenceStepsPerMinute case final cadence?) {
      insights.add(
        Insight(
          title: 'Estimated cadence',
          message:
              '${cadence.toStringAsFixed(0)} steps/min is a simulator-derived estimate, not a validated gait measurement.',
        ),
      );
    }

    if (baselineComparison?.percentDifference case final change?) {
      if (change.abs() >= 12) {
        final direction = change > 0 ? 'higher' : 'lower';
        insights.add(
          Insight(
            title: 'Compared with prior demos',
            message:
                'Mean normalized load was ${change.abs().toStringAsFixed(0)}% '
                '$direction than the established personal demo reference '
                '(${baselineComparison!.baseline.sessionCount} valid sessions).',
          ),
        );
      }
    }

    for (final flag in metrics.qualityFlags) {
      insights.add(
        Insight(title: 'Data limitation', message: flag, caution: true),
      );
    }
    return insights;
  }
}
