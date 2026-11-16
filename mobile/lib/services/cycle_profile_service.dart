import 'dart:math' as math;

import '../models/gait_analysis.dart';
import '../models/sensor_frame.dart';

class CycleProfile {
  const CycleProfile(this.cycleIndex, this.values);
  final int cycleIndex;
  final List<double> values;
}

class CycleProfileResult {
  const CycleProfileResult(
    this.profiles,
    this.rejected,
    this.mean,
    this.deviation,
  );
  final List<CycleProfile> profiles;
  final Map<int, String> rejected;
  final List<double>? mean;
  final List<double>? deviation;
}

/// Resamples actual timestamps to percent of detected contact. Never stretches
/// array indices across missing packets. No inference of anatomical phases.
class CycleProfileService {
  const CycleProfileService();
  CycleProfileResult build(
    List<SensorFrame> frames,
    List<DetectedGaitCycle> cycles, {
    int? zone,
    int points = 51,
    int maximumGapMs = 100,
  }) {
    if (points < 2 ||
        maximumGapMs <= 0 ||
        (zone != null && (zone < 0 || zone >= 8))) {
      throw ArgumentError('Invalid profile configuration');
    }
    final profiles = <CycleProfile>[];
    final rejected = <int, String>{};
    final ordered =
        frames.length >= 2 &&
        List.generate(
          frames.length - 1,
          (i) => frames[i + 1].timestamp.isAfter(frames[i].timestamp),
        ).every((v) => v);
    final origin = frames.isEmpty ? DateTime(1970) : frames.first.timestamp;
    final times = frames
        .map((f) => f.timestamp.difference(origin).inMicroseconds / 1000)
        .toList();
    for (var ci = 0; ci < cycles.length; ci++) {
      final cycle = cycles[ci];
      if (!ordered ||
          !cycle.isValid ||
          cycle.startOffsetMs < 0 ||
          cycle.endOffsetMs > times.last) {
        rejected[ci] = 'Incomplete or invalid event timing';
        continue;
      }
      var low = 0;
      var high = times.length - 1;
      while (low < high) {
        final mid = (low + high) ~/ 2;
        if (times[mid] < cycle.startOffsetMs) {
          low = mid + 1;
        } else {
          high = mid;
        }
      }
      var cursor = math.max(0, low - 1);
      final samples = <double>[];
      String? failure;
      for (var i = 0; i < points; i++) {
        final target =
            cycle.startOffsetMs +
            cycle.estimatedStanceDurationMs * i / (points - 1);
        while (cursor + 1 < times.length - 1 && times[cursor + 1] < target) {
          cursor++;
        }
        final left = frames[cursor];
        final right = frames[cursor + 1];
        final delta = times[cursor + 1] - times[cursor];
        if (delta > maximumGapMs) {
          failure = 'Gap exceeds $maximumGapMs ms';
          break;
        }
        if ([
          ...left.loads,
          ...right.loads,
        ].any((v) => !v.isFinite || v < 0 || v > 100)) {
          failure = 'Invalid sensor indices';
          break;
        }
        final a = zone == null ? left.meanLoad : left.loads[zone];
        final b = zone == null ? right.meanLoad : right.loads[zone];
        samples.add(
          a + (b - a) * ((target - times[cursor]) / delta).clamp(0, 1),
        );
      }
      if (failure != null) {
        rejected[ci] = failure;
      } else {
        profiles.add(CycleProfile(ci, List.unmodifiable(samples)));
      }
    }
    List<double>? mean;
    List<double>? deviation;
    if (profiles.length >= 3) {
      mean = List.generate(
        points,
        (i) =>
            profiles.fold<double>(0, (sum, p) => sum + p.values[i]) /
            profiles.length,
      );
      deviation = List.generate(
        points,
        (i) => math.sqrt(
          profiles.fold<double>(
                0,
                (sum, p) => sum + math.pow(p.values[i] - mean![i], 2),
              ) /
              profiles.length,
        ),
      );
    }
    return CycleProfileResult(
      List.unmodifiable(profiles),
      Map.unmodifiable(rejected),
      mean,
      deviation,
    );
  }
}
