import '../models/personal_baseline.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';
import '../models/backend_models.dart';

/// Converts an already-saved local session into the exact FastAPI v1 summary
/// schema. Raw frames, local database records, and identity data are excluded.
class SessionBackendMapper {
  const SessionBackendMapper();

  BackendSessionAnalysisRequest map(
    WalkingSession session, {
    BaselineComparison? baselineComparison,
  }) {
    final metrics = session.metrics;
    final gait = metrics.gaitAnalysis;
    return BackendSessionAnalysisRequest(<String, Object?>{
      'schema_version': 'smartsol.session-summary.v1',
      'consent_to_transmit': true,
      'data_source': session.isSimulated ? 'simulated' : 'physical_sensor',
      'pressure_unit_status': 'normalized_load_index',
      'session_duration_seconds': session.activeDuration.inMilliseconds / 1000,
      'zone_summaries': SensorZone.values
          .map(
            (zone) => <String, Object>{
              'zone': zone.backendWireName,
              'average_load_index': metrics.averageByZone[zone] ?? 0,
              'minimum_load_index': metrics.minimumByZone[zone] ?? 0,
              'maximum_load_index': metrics.maximumByZone[zone] ?? 0,
            },
          )
          .toList(growable: false),
      'regional_load_indices': metrics.regionalLoadIndices,
      'data_quality_flags': metrics.qualityFlags,
      'gait_metrics': <String, Object?>{
        'detected_cycle_count': gait.cycleCount,
        'estimated_cadence_spm': gait.estimatedCadenceSpm,
        'estimated_stance_duration_ms': gait.averageStanceDurationMs,
        'loading_duration_ms': gait.averageLoadingDurationMs,
        'unloading_duration_ms': gait.averageUnloadingDurationMs,
        'step_interval_variability_percent':
            gait.stepIntervalVariabilityPercent,
        'peak_load_variability_percent': gait.peakLoadVariabilityPercent,
      },
      if (baselineComparison != null)
        'baseline_comparison': <String, Object?>{
          'baseline_session_count': baselineComparison.baseline.sessionCount,
          'mean_load_percent_difference': baselineComparison.percentDifference,
          'mean_load_z_score':
              baselineComparison.standardDeviationsFromBaseline,
          'persistent_deviation_candidate':
              baselineComparison.isPersistentDeviationCandidate,
        },
    });
  }
}

extension on SensorZone {
  String get backendWireName => switch (this) {
    SensorZone.heelMedial => 'heel_medial',
    SensorZone.heelLateral => 'heel_lateral',
    SensorZone.midfootLateral => 'midfoot_lateral',
    SensorZone.mth1 => 'mth1',
    SensorZone.mth2_3 => 'mth2_3',
    SensorZone.mth5 => 'mth5',
    SensorZone.bigToe => 'big_toe',
    SensorZone.toes2_4 => 'toes_2_4',
  };
}
