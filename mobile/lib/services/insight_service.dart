import '../models/personal_baseline.dart';
import '../models/session_metrics.dart';
import '../models/sensor_zone.dart';
import '../utils/pressure_units.dart';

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
      'Readings are simulated values shown in approximate kPa (full scale = 400 kPa). Calibrated physical pressure sensors are unavailable. Data is for demonstration and engineering development, not clinical diagnosis.';

  List<Insight> build(
    SessionMetrics metrics, {
    BaselineComparison? baselineComparison,
  }) {
    final insights = <Insight>[
      Insight(
        title: 'Demo session summary',
        message:
            '${metrics.estimatedSteps} estimated demo steps (${metrics.estimatedSteps ~/ 2} single-foot strides) were found across ${metrics.sampleCount} simulated frames.',
      ),
    ];

    if (metrics.averageByZone.isNotEmpty) {
      final strongest = metrics.peakAverageZone;
      final load = metrics.averageByZone[strongest] ?? 0.0;
      insights.add(
        Insight(
          title: 'Regional pattern',
          message:
              '${strongest.label} had the highest average pressure (${formatPressure(load)}).',
        ),
      );
    }

    if (metrics.cadenceStepsPerMinute case final cadence?) {
      insights.add(
        Insight(
          title: 'Estimated cadence',
          message:
              '${cadence.toStringAsFixed(0)} steps/min (both feet, estimated from single-foot strides). Normal adult walking cadence is typically 100–120 steps/min.',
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
                'Mean pressure was ${change.abs().toStringAsFixed(0)}% '
                '$direction than the established personal demo reference '
                '(${baselineComparison!.baseline.sessionCount} valid sessions).',
          ),
        );
      }
    }

    // Consolidate overlapping simulation & calibration disclaimers into one clean card
    var hasGeneralLimitation = false;
    for (final flag in metrics.qualityFlags) {
      final isGenericDisclaimer = flag.contains('Simulated') ||
          flag.contains('approximate kPa') ||
          flag.contains('normalized') ||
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
