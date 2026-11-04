/// Data-quality conditions for an eight-zone, single-insole recording.
///
/// These are engineering checks, not medical findings. Current SmartSol
/// readings are normalized load indices and have no physical pressure
/// calibration.
enum GaitQualityIssue {
  insufficientFrames,
  invalidTimestamps,
  invalidSensorValues,
  saturatedChannel,
  lowSignal,
  incompleteSession,
  insufficientCycles,
  calibrationUnavailable,
  simulatedData,
}

extension GaitQualityIssueDetails on GaitQualityIssue {
  String get message => switch (this) {
    GaitQualityIssue.insufficientFrames =>
      'Too few sensor frames were recorded for a reliable pattern estimate.',
    GaitQualityIssue.invalidTimestamps =>
      'Frame timestamps are incomplete or out of order.',
    GaitQualityIssue.invalidSensorValues =>
      'One or more sensor readings were missing or invalid.',
    GaitQualityIssue.saturatedChannel =>
      'One or more channels spent substantial time near the measurement limit.',
    GaitQualityIssue.lowSignal =>
      'The recording did not contain enough changing load signal.',
    GaitQualityIssue.incompleteSession =>
      'The recording was too short for a useful walking-pattern estimate.',
    GaitQualityIssue.insufficientCycles =>
      'Fewer than three repeatable loading cycles were detected.',
    GaitQualityIssue.calibrationUnavailable => 'Values are normalized indices; calibrated pressure units are unavailable.',
    GaitQualityIssue.simulatedData =>
      'This is simulated data and is only suitable for a demonstration.',
  };

  bool get blocksPatternAssessment => switch (this) {
    GaitQualityIssue.insufficientFrames ||
    GaitQualityIssue.invalidTimestamps ||
    GaitQualityIssue.invalidSensorValues ||
    GaitQualityIssue.lowSignal ||
    GaitQualityIssue.incompleteSession ||
    GaitQualityIssue.insufficientCycles => true,
    GaitQualityIssue.saturatedChannel ||
    GaitQualityIssue.calibrationUnavailable ||
    GaitQualityIssue.simulatedData => false,
  };
}

/// A repeatable rearfoot-triggered loading cycle inferred from normalized data.
/// Timing values are estimates, not validated clinical gait events.
class DetectedGaitCycle {
  const DetectedGaitCycle({
    required this.startOffsetMs,
    required this.peakOffsetMs,
    required this.endOffsetMs,
    required this.peakLoadIndex,
  });

  final int startOffsetMs;
  final int peakOffsetMs;
  final int endOffsetMs;
  final double peakLoadIndex;

  int get estimatedStanceDurationMs => endOffsetMs - startOffsetMs;
  int get estimatedLoadingDurationMs => peakOffsetMs - startOffsetMs;
  int get estimatedUnloadingDurationMs => endOffsetMs - peakOffsetMs;

  Map<String, Object?> toJson() => <String, Object?>{
    'startOffsetMs': startOffsetMs,
    'peakOffsetMs': peakOffsetMs,
    'endOffsetMs': endOffsetMs,
    'peakLoadIndex': peakLoadIndex,
  };

  factory DetectedGaitCycle.fromJson(Map<String, dynamic> json) =>
      DetectedGaitCycle(
        startOffsetMs: (json['startOffsetMs'] as num?)?.toInt() ?? 0,
        peakOffsetMs: (json['peakOffsetMs'] as num?)?.toInt() ?? 0,
        endOffsetMs: (json['endOffsetMs'] as num?)?.toInt() ?? 0,
        peakLoadIndex: (json['peakLoadIndex'] as num?)?.toDouble() ?? 0,
      );
}

/// Non-clinical, single-insole gait-pattern estimates produced locally.
class GaitAnalysis {
  const GaitAnalysis({
    required this.cycles,
    required this.estimatedCadenceSpm,
    required this.averageStanceDurationMs,
    required this.averageLoadingDurationMs,
    required this.averageUnloadingDurationMs,
    required this.stepIntervalVariabilityPercent,
    required this.peakLoadVariabilityPercent,
    required this.qualityIssues,
  });

  static const GaitAnalysis empty = GaitAnalysis(
    cycles: <DetectedGaitCycle>[],
    estimatedCadenceSpm: null,
    averageStanceDurationMs: null,
    averageLoadingDurationMs: null,
    averageUnloadingDurationMs: null,
    stepIntervalVariabilityPercent: null,
    peakLoadVariabilityPercent: null,
    qualityIssues: <GaitQualityIssue>[GaitQualityIssue.insufficientFrames],
  );

  final List<DetectedGaitCycle> cycles;
  final double? estimatedCadenceSpm;
  final double? averageStanceDurationMs;
  final double? averageLoadingDurationMs;
  final double? averageUnloadingDurationMs;
  final double? stepIntervalVariabilityPercent;
  final double? peakLoadVariabilityPercent;
  final List<GaitQualityIssue> qualityIssues;

  int get cycleCount => cycles.length;
  bool get isSuitableForPatternComparison =>
      cycleCount >= 3 &&
      !qualityIssues.any((issue) => issue.blocksPatternAssessment);
  bool get isSimulated =>
      qualityIssues.contains(GaitQualityIssue.simulatedData);

  Map<String, Object?> toJson() => <String, Object?>{
    'cycles': cycles.map((cycle) => cycle.toJson()).toList(growable: false),
    'estimatedCadenceSpm': estimatedCadenceSpm,
    'averageStanceDurationMs': averageStanceDurationMs,
    'averageLoadingDurationMs': averageLoadingDurationMs,
    'averageUnloadingDurationMs': averageUnloadingDurationMs,
    'stepIntervalVariabilityPercent': stepIntervalVariabilityPercent,
    'peakLoadVariabilityPercent': peakLoadVariabilityPercent,
    'qualityIssues': qualityIssues.map((issue) => issue.name).toList(),
  };

  factory GaitAnalysis.fromJson(Map<String, dynamic>? json) {
    if (json == null || json.isEmpty) return empty;
    final rawCycles = json['cycles'] as List<dynamic>? ?? const <dynamic>[];
    final rawIssues =
        json['qualityIssues'] as List<dynamic>? ?? const <dynamic>[];
    return GaitAnalysis(
      cycles: rawCycles
          .whereType<Map<String, dynamic>>()
          .map(DetectedGaitCycle.fromJson)
          .toList(growable: false),
      estimatedCadenceSpm: (json['estimatedCadenceSpm'] as num?)?.toDouble(),
      averageStanceDurationMs: (json['averageStanceDurationMs'] as num?)
          ?.toDouble(),
      averageLoadingDurationMs: (json['averageLoadingDurationMs'] as num?)
          ?.toDouble(),
      averageUnloadingDurationMs: (json['averageUnloadingDurationMs'] as num?)
          ?.toDouble(),
      stepIntervalVariabilityPercent:
          (json['stepIntervalVariabilityPercent'] as num?)?.toDouble(),
      peakLoadVariabilityPercent: (json['peakLoadVariabilityPercent'] as num?)
          ?.toDouble(),
      qualityIssues: rawIssues
          .map(
            (value) => GaitQualityIssue.values
                .where((issue) => issue.name == value)
                .firstOrNull,
          )
          .whereType<GaitQualityIssue>()
          .toList(growable: false),
    );
  }
}
