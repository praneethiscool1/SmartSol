import 'sensor_zone.dart';
import 'gait_analysis.dart';

/// Derived, non-diagnostic measurements calculated from a completed session.
class SessionMetrics {
  const SessionMetrics({
    required this.sampleCount,
    required this.estimatedSteps,
    required this.cadenceStepsPerMinute,
    required this.averageByZone,
    required this.minimumByZone,
    required this.maximumByZone,
    required this.regionalLoadIndices,
    required this.qualityFlags,
    this.gaitAnalysis = GaitAnalysis.empty,
  });

  final int sampleCount;
  final int estimatedSteps;
  final double? cadenceStepsPerMinute;
  final Map<SensorZone, double> averageByZone;
  final Map<SensorZone, double> minimumByZone;
  final Map<SensorZone, double> maximumByZone;
  final Map<String, double> regionalLoadIndices;
  final List<String> qualityFlags;
  final GaitAnalysis gaitAnalysis;

  double get meanLoad => averageByZone.isEmpty
      ? 0.0
      : averageByZone.values.reduce((sum, value) => sum + value) /
          averageByZone.length;

  /// Highest single-zone load index reached during the session (shown to the
  /// user as peak kPa via `pressure_units.dart`).
  double get peakLoad => maximumByZone.isEmpty
      ? 0.0
      : maximumByZone.values.reduce((a, b) => a > b ? a : b);

  SensorZone get peakAverageZone => averageByZone.isEmpty
      ? SensorZone.heelMedial
      : averageByZone.entries
          .reduce((current, next) => current.value >= next.value ? current : next)
          .key;
}
