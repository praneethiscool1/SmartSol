import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/gait_analysis.dart';
import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';
import '../models/session_metrics.dart';

class AnalyticsService {
  const AnalyticsService();

  /// Runs session calculation in a background isolate for sessions with 50+ frames
  /// to keep the main UI thread responsive during session finalization.
  Future<SessionMetrics> calculateAsync({
    required List<SensorFrame> frames,
    required Duration activeDuration,
  }) async {
    if (frames.length < 50) {
      return calculate(frames: frames, activeDuration: activeDuration);
    }
    return compute(
      _calculateWorker,
      _AnalyticsWorkerPayload(frames: frames, activeDuration: activeDuration),
    );
  }

  SessionMetrics calculate({
    required List<SensorFrame> frames,
    required Duration activeDuration,
  }) {
    final averages = <SensorZone, double>{};
    final minimums = <SensorZone, double>{};
    final maximums = <SensorZone, double>{};

    for (final zone in SensorZone.values) {
      final values = frames.map((frame) => frame.valueFor(zone)).toList();
      averages[zone] = values.isEmpty
          ? 0
          : values.reduce((sum, value) => sum + value) / values.length;
      minimums[zone] = values.isEmpty ? 0 : values.reduce(_min);
      maximums[zone] = values.isEmpty ? 0 : values.reduce(_max);
    }

    final regional = <String, double>{
      'Rearfoot': _mean(<double>[
        averages[SensorZone.heelMedial]!,
        averages[SensorZone.heelLateral]!,
      ]),
      'Midfoot': averages[SensorZone.midfootLateral]!,
      'Forefoot': _mean(<double>[
        averages[SensorZone.mth1]!,
        averages[SensorZone.mth2_3]!,
        averages[SensorZone.mth5]!,
        averages[SensorZone.bigToe]!,
        averages[SensorZone.toes2_4]!,
      ]),
    };

    final singleFootContacts = _estimateSteps(frames);
    // In human bipedal walking, each single-foot contact represents one stride.
    // Total estimated steps counts both feet (assuming symmetric gait: 2 steps per stride).
    final estimatedSteps = singleFootContacts * 2;
    final seconds = activeDuration.inMilliseconds / 1000;
    final cadence = seconds > 0 && estimatedSteps > 0
        ? estimatedSteps * 60 / seconds
        : null;

    final flags = <String>[];
    if (frames.length < 20) {
      flags.add('Short recording: trend estimates are limited.');
    }
    if (activeDuration < const Duration(seconds: 5)) {
      flags.add('Record at least five seconds for a more useful demo summary.');
    }
    if (frames.any((f) => f.isSimulated)) {
      flags.add(
        'Simulated demo data in normalized load indices — not clinical pressure or diagnosis.',
      );
    }
    final gaitAnalysis = _analyseGait(
      frames: frames,
      activeDuration: activeDuration,
    );
    flags.addAll(
      gaitAnalysis.qualityIssues
          .map((issue) => issue.message)
          .where((message) => !flags.contains(message)),
    );

    return SessionMetrics(
      sampleCount: frames.length,
      estimatedSteps: estimatedSteps,
      cadenceStepsPerMinute: cadence,
      averageByZone: averages,
      minimumByZone: minimums,
      maximumByZone: maximums,
      regionalLoadIndices: regional,
      qualityFlags: flags,
      gaitAnalysis: gaitAnalysis,
    );
  }

  int _estimateSteps(List<SensorFrame> frames) {
    if (frames.length < 3) return 0;
    final totals = frames.map((frame) => frame.meanLoad).toList();
    var count = 0;
    var lastPeakTime = frames.first.timestamp.subtract(
      const Duration(seconds: 1),
    );
    for (var index = 1; index < totals.length - 1; index++) {
      final isPeak =
          totals[index] >= totals[index - 1] &&
          totals[index] > totals[index + 1] &&
          totals[index] > 20;
      if (isPeak &&
          frames[index].timestamp.difference(lastPeakTime) >=
              const Duration(milliseconds: 480)) {
        count++;
        lastPeakTime = frames[index].timestamp;
      }
    }
    return count;
  }

  GaitAnalysis _analyseGait({
    required List<SensorFrame> frames,
    required Duration activeDuration,
  }) {
    final issues = <GaitQualityIssue>[GaitQualityIssue.calibrationUnavailable];
    if (frames.any((frame) => frame.isSimulated)) {
      issues.add(GaitQualityIssue.simulatedData);
    }
    if (frames.length < 30) issues.add(GaitQualityIssue.insufficientFrames);
    if (activeDuration < const Duration(seconds: 5)) {
      issues.add(GaitQualityIssue.incompleteSession);
    }
    if (_hasInvalidTimestamps(frames)) {
      issues.add(GaitQualityIssue.invalidTimestamps);
    }
    if (frames.any(
      (frame) => frame.loads.any((value) => !value.isFinite || value < 0),
    )) {
      issues.add(GaitQualityIssue.invalidSensorValues);
    }
    if (_hasSustainedSaturation(frames)) {
      issues.add(GaitQualityIssue.saturatedChannel);
    }

    final overall = frames.map((frame) => frame.meanLoad).toList();
    if (overall.isEmpty || overall.reduce(_max) < 12) {
      issues.add(GaitQualityIssue.lowSignal);
    }
    if (List.generate(
      max(0, frames.length - 1),
      (i) =>
          frames[i + 1].sequence > frames[i].sequence + 1 ||
          frames[i + 1].timestamp
                  .difference(frames[i].timestamp)
                  .inMilliseconds >
              200,
    ).any((gap) => gap)) {
      issues.add(GaitQualityIssue.missingFrames);
    }
    final cycles = _detectCycles(frames);
    if (cycles.length < 3) issues.add(GaitQualityIssue.insufficientCycles);
    final intervals = <double>[
      for (var index = 1; index < cycles.length; index++)
        (cycles[index].startOffsetMs - cycles[index - 1].startOffsetMs)
            .toDouble(),
    ];
    final meanInterval = intervals.isEmpty ? 0.0 : _mean(intervals);
    // Cycle interval is a single-foot stride period (~1080 ms in simulator).
    // Both-feet cadence = (60000 / stride interval) * 2 steps/min (~111 spm).
    final cadence = meanInterval > 0 ? (60000 / meanInterval) * 2 : null;
    return GaitAnalysis(
      cycles: cycles,
      estimatedCadenceSpm: cadence,
      averageStanceDurationMs: _meanOrNull(
        cycles.map((cycle) => cycle.estimatedStanceDurationMs.toDouble()),
      ),
      averageLoadingDurationMs: _meanOrNull(
        cycles.map((cycle) => cycle.estimatedLoadingDurationMs.toDouble()),
      ),
      averageUnloadingDurationMs: _meanOrNull(
        cycles.map((cycle) => cycle.estimatedUnloadingDurationMs.toDouble()),
      ),
      stepIntervalVariabilityPercent: _coefficientOfVariation(intervals),
      peakLoadVariabilityPercent: _coefficientOfVariation(
        cycles.map((cycle) => cycle.peakLoadIndex),
      ),
      qualityIssues: List<GaitQualityIssue>.unmodifiable(issues),
    );
  }

  bool _hasInvalidTimestamps(List<SensorFrame> frames) {
    for (var index = 1; index < frames.length; index++) {
      if (!frames[index].timestamp.isAfter(frames[index - 1].timestamp)) {
        return true;
      }
    }
    return false;
  }

  bool _hasSustainedSaturation(List<SensorFrame> frames) {
    if (frames.isEmpty) return false;
    const saturationIndex = 99.5;
    final allowed = max(2, (frames.length * 0.05).ceil());
    for (var zone = 0; zone < SensorZone.values.length; zone++) {
      final saturated = frames
          .where((frame) => frame.loads[zone] >= saturationIndex)
          .length;
      if (saturated >= allowed) return true;
    }
    return false;
  }

  List<DetectedGaitCycle> _detectCycles(List<SensorFrame> frames) {
    if (frames.length < 3 || _hasInvalidTimestamps(frames)) {
      return const <DetectedGaitCycle>[];
    }
    const rearfootContactThreshold = 12.0;
    const overallActiveThreshold = 8.0;
    final starts = <int>[];
    var wasBelowThreshold = true;
    for (var index = 0; index < frames.length; index++) {
      final rearfoot =
          (frames[index].loads[SensorZone.heelMedial.index] +
              frames[index].loads[SensorZone.heelLateral.index]) /
          2;
      if (wasBelowThreshold && rearfoot >= rearfootContactThreshold) {
        if (starts.isEmpty ||
            frames[index].timestamp
                    .difference(frames[starts.last].timestamp)
                    .inMilliseconds >=
                480) {
          starts.add(index);
        }
      }
      wasBelowThreshold = rearfoot < rearfootContactThreshold;
    }

    final cycles = <DetectedGaitCycle>[];
    for (var cycleIndex = 0; cycleIndex < starts.length; cycleIndex++) {
      final start = starts[cycleIndex];
      final limit = cycleIndex + 1 < starts.length
          ? starts[cycleIndex + 1]
          : frames.length - 1;
      var peak = start;
      for (var index = start + 1; index <= limit; index++) {
        if (frames[index].meanLoad > frames[peak].meanLoad) peak = index;
      }
      var end = limit;
      for (var index = peak + 1; index < limit; index++) {
        if (frames[index].meanLoad < overallActiveThreshold) {
          end = index;
          break;
        }
      }
      if (end <= start || peak <= start || peak >= end) continue;
      final startTime = frames.first.timestamp;
      cycles.add(
        DetectedGaitCycle(
          startOffsetMs: frames[start].timestamp
              .difference(startTime)
              .inMilliseconds,
          peakOffsetMs: frames[peak].timestamp
              .difference(startTime)
              .inMilliseconds,
          endOffsetMs: frames[end].timestamp
              .difference(startTime)
              .inMilliseconds,
          peakLoadIndex: frames[peak].meanLoad,
        ),
      );
    }
    return List<DetectedGaitCycle>.unmodifiable(cycles);
  }

  double? _meanOrNull(Iterable<double> values) {
    final list = values.toList(growable: false);
    return list.isEmpty ? null : _mean(list);
  }

  double? _coefficientOfVariation(Iterable<double> values) {
    final list = values.toList(growable: false);
    if (list.length < 2) return null;
    final mean = _mean(list);
    if (mean == 0) return null;
    final variance =
        list.map((value) => pow(value - mean, 2)).reduce((a, b) => a + b) /
        list.length;
    return sqrt(variance) / mean * 100;
  }

  double _mean(List<double> values) =>
      values.reduce((sum, value) => sum + value) / values.length;

  double _min(double left, double right) => left < right ? left : right;
  double _max(double left, double right) => left > right ? left : right;
}

SessionMetrics _calculateWorker(_AnalyticsWorkerPayload payload) {
  return const AnalyticsService().calculate(
    frames: payload.frames,
    activeDuration: payload.activeDuration,
  );
}

class _AnalyticsWorkerPayload {
  const _AnalyticsWorkerPayload({
    required this.frames,
    required this.activeDuration,
  });

  final List<SensorFrame> frames;
  final Duration activeDuration;
}
