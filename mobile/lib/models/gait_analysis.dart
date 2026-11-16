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
  interruptedRecording,
  missingFrames,
}

extension GaitQualityIssueDetails on GaitQualityIssue {
  String get message => switch (this) {
    GaitQualityIssue.missingFrames =>
      'Gaps in the frame stream limit timing and baseline comparisons.',
    GaitQualityIssue.interruptedRecording =>
      'Recovered interrupted recording; excluded from personal baselines.',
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
    GaitQualityIssue.missingFrames ||
    GaitQualityIssue.saturatedChannel ||
    GaitQualityIssue.interruptedRecording ||
    GaitQualityIssue.insufficientFrames ||
    GaitQualityIssue.invalidTimestamps ||
    GaitQualityIssue.invalidSensorValues ||
    GaitQualityIssue.lowSignal ||
    GaitQualityIssue.incompleteSession ||
    GaitQualityIssue.insufficientCycles => true,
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

/// Gait phase breakdown helpers derived from the rearfoot-trigger timing
/// already stored in [DetectedGaitCycle].
///
/// These are engineering estimates from a single insole with 8 normalized
/// zones. They are **not** clinically measured gait phases from optical
/// motion capture or an instrumented treadmill.
extension GaitPhaseBreakdown on DetectedGaitCycle {
  /// Whether the cycle has internally consistent timing
  /// (start <= peak <= end and non-zero stance duration).
  bool get isValid =>
      startOffsetMs <= peakOffsetMs &&
      peakOffsetMs <= endOffsetMs &&
      estimatedStanceDurationMs > 0;

  /// Loading duration clamped to non-negative.
  int get loadingDurationMs =>
      (peakOffsetMs - startOffsetMs).clamp(0, estimatedStanceDurationMs.abs());

  /// Unloading duration clamped to non-negative.
  int get unloadingDurationMs =>
      (endOffsetMs - peakOffsetMs).clamp(0, estimatedStanceDurationMs.abs());

  /// Estimated mid-stance / flat-foot duration: the stance time remaining
  /// after subtracting loading and unloading phases. For the current
  /// rearfoot-trigger detection this is typically zero because peak is a
  /// single point in time, but it is included for completeness and will
  /// become useful if the cycle detector is later refined to identify
  /// separate mid-stance events.
  int get midStanceDurationMs {
    final stance = estimatedStanceDurationMs;
    if (stance <= 0) return 0;
    final remaining = stance - loadingDurationMs - unloadingDurationMs;
    return remaining.clamp(0, stance);
  }

  /// Loading phase as a percentage of total stance (0.0–100.0).
  /// Returns 0.0 for invalid cycles.
  double get loadingPercent {
    final stance = estimatedStanceDurationMs;
    if (stance <= 0) return 0.0;
    return (loadingDurationMs / stance * 100).clamp(0.0, 100.0);
  }

  /// Unloading phase as a percentage of total stance (0.0–100.0).
  /// Returns 0.0 for invalid cycles.
  double get unloadingPercent {
    final stance = estimatedStanceDurationMs;
    if (stance <= 0) return 0.0;
    return (unloadingDurationMs / stance * 100).clamp(0.0, 100.0);
  }

  /// Mid-stance as a percentage of total stance (0.0–100.0).
  double get midStancePercent {
    final stance = estimatedStanceDurationMs;
    if (stance <= 0) return 0.0;
    return (midStanceDurationMs / stance * 100).clamp(0.0, 100.0);
  }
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
