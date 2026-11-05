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

  static const String consolidatedDisclaimer =
      'Readings are simulated normalized indices (0–100), not physical pressure. Calibrated pressure units (kPa) are unavailable. Data is for demonstration and engineering development, not clinical diagnosis.';

  List<Insight> build(
    SessionMetrics metrics, {
    BaselineComparison? baselineComparison,
  }) {
    final insights = <Insight>[
      Insight(
        title: 'Demo session summary',
        message:
            '${metrics.estimatedSteps} estimated demo gait cycles were found across ${metrics.sampleCount} simulated frames.',
      ),
    ];

    if (metrics.averageByZone.isNotEmpty) {
      final strongest = metrics.peakAverageZone;
      final load = metrics.averageByZone[strongest] ?? 0.0;
      insights.add(
        Insight(
          title: 'Regional pattern',
          message:
              '${strongest.label} had the highest average normalized load index (${load.toStringAsFixed(1)} / 100).',
        ),
      );
    }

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

    // Consolidate overlapping simulation & calibration disclaimers into one clean card
    var hasGeneralLimitation = false;
    for (final flag in metrics.qualityFlags) {
      final isGenericDisclaimer = flag.contains('Simulated normalized') ||
          flag.contains('calibrated pressure') ||
          flag.contains('simulated data');

      if (isGenericDisclaimer) {
        hasGeneralLimitation = true;
      } else {
        // Recording-specific quality issue (e.g. short recording, saturation, etc.)
        insights.add(
          Insight(title: 'Recording quality flag', message: flag, caution: true),
        );
      }
    }

    if (hasGeneralLimitation) {
      insights.add(
        const Insight(
          title: 'Data & engineering limitations',
          message: consolidatedDisclaimer,
          caution: true,
        ),
      );
    }

    return insights;
  }
}
