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
      'Readings are simulated demo pressures shown in approximate kPa (100 index points = 400 kPa). They are not calibrated sensor measurements. Data is for demonstration and engineering development, not clinical diagnosis.';

  List<Insight> build(
    SessionMetrics metrics, {
    BaselineComparison? baselineComparison,
  }) {
    final insights = <Insight>[
      Insight(
        title: metrics.gaitAnalysis.isSimulated
            ? 'Demo session summary'
            : 'Session summary',
        message:
            '${metrics.estimatedSteps} estimated steps (${metrics.estimatedSteps ~/ 2} single-foot contacts) were found across ${metrics.sampleCount} ${metrics.gaitAnalysis.isSimulated ? "simulated" : "recorded"} frames.',
      ),
    ];

    if (metrics.averageByZone.isNotEmpty) {
      final strongest = metrics.peakAverageZone;
      final load = metrics.averageByZone[strongest] ?? 0.0;
      insights.add(
        Insight(
          title: 'Regional pattern',
          message:
              '${strongest.label} had the highest average load (${formatSessionPressure(load, isSimulated: metrics.gaitAnalysis.isSimulated)}).',
        ),
      );
    }

    if (metrics.cadenceStepsPerMinute case final cadence?) {
      insights.add(
        Insight(
          title: 'Estimated cadence',
          message:
              '${cadence.toStringAsFixed(0)} steps/min (both feet, estimated from single-foot strides). This assumes two steps per single-foot stride; it is not a direct measurement of both feet.',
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
                'Mean load was ${change.abs().toStringAsFixed(0)}% '
                '$direction than the established personal demo reference '
                '(${baselineComparison!.baseline.sessionCount} valid sessions).',
          ),
        );
      }
    }

    // Consolidate overlapping simulation & calibration disclaimers into one clean card
    var hasGeneralLimitation = false;
    for (final flag in metrics.qualityFlags) {
      final isGenericDisclaimer =
          flag.contains('Simulated') ||
          flag.contains('normalized load indices') ||
          flag.contains('normalized') ||
          flag.contains('kPa') ||
          flag.contains('calibrated pressure') ||
          flag.contains('simulated data');

      if (isGenericDisclaimer) {
        hasGeneralLimitation = true;
      } else {
        // Recording-specific quality issue (e.g. short recording, saturation, etc.)
        insights.add(
          Insight(
            title: 'Recording quality flag',
            message: flag,
            caution: true,
          ),
        );
      }
    }

    if (hasGeneralLimitation) {
      insights.add(
        Insight(
          title: 'Data & engineering limitations',
          message: metrics.gaitAnalysis.isSimulated ? consolidatedDisclaimer : 'Recorded values are not yet pressure-calibrated, so no kPa values are shown as measurements. Clinical validation is unavailable.',
          caution: true,
        ),
      );
    }

    return insights;
  }
}
