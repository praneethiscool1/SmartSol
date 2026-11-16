import 'package:flutter/foundation.dart';

import '../models/gait_analysis.dart';
import '../models/sensor_frame.dart';
import '../models/sensor_zone.dart';

/// A single instantaneous Centre-of-Load point derived from one [SensorFrame].
///
/// Coordinates are in the same normalized (0–1) space as the foot silhouette
/// used in [FootPressureMap]. The y-axis runs from 0.0 (toe end) to 1.0
/// (heel end).
///
/// This is **not** a clinically validated Centre of Pressure (CoP). It is an
/// estimated weighted centroid of eight discrete normalized load indices.
@immutable
class CentreOfLoadPoint {
  const CentreOfLoadPoint({
    required this.x,
    required this.y,
    required this.timestamp,
    required this.sequence,
    required this.totalLoad,
  });

  /// Normalized x coordinate (0.0 = lateral / little-toe side,
  /// 1.0 = medial / big-toe side), matching the foot map.
  final double x;

  /// Normalized y coordinate (0.0 = toe end, 1.0 = heel end).
  final double y;

  /// The original frame timestamp, preserved for replay synchronization.
  final DateTime timestamp;

  /// The original frame sequence number.
  final int sequence;

  /// Sum of all eight zone loads for this frame.
  final double totalLoad;
}

/// The CoL trajectory for a complete session or a portion of one.
@immutable
class CentreOfLoadTrajectory {
  const CentreOfLoadTrajectory({
    required this.points,
    required this.totalFrames,
    required this.stanceFrames,
    required this.swingFrames,
  });

  /// Ordered list of valid stance-phase CoL points (total load >= threshold).
  final List<CentreOfLoadPoint> points;

  /// Total number of frames in the source data.
  final int totalFrames;

  /// Number of frames with sufficient load for centroid calculation.
  final int stanceFrames;

  /// Number of frames below the load threshold (swing / low-load phase).
  final int swingFrames;

  /// Whether the trajectory has enough points to render meaningfully.
  bool get hasData => points.length >= 2;
}

/// The averaged CoL trajectory for a single detected gait cycle.
@immutable
class CycleTrajectory {
  const CycleTrajectory({
    required this.cycleIndex,
    required this.points,
    required this.startOffsetMs,
    required this.endOffsetMs,
  });

  /// Zero-based index of this cycle in the session's detected cycle list.
  final int cycleIndex;

  /// CoL points within this cycle's time window (stance-phase only).
  final List<CentreOfLoadPoint> points;

  /// Cycle start offset in milliseconds from session start.
  final int startOffsetMs;

  /// Cycle end offset in milliseconds from session start.
  final int endOffsetMs;

  bool get hasData => points.length >= 2;
}

/// Pure mathematical service for Centre-of-Load calculations.
///
/// Uses the canonical eight-zone sensor coordinates from [FootPressureMap]
/// to compute a weighted 2D centroid for each frame. No UI dependencies.
class CentreOfLoadService {
  const CentreOfLoadService();

  /// Minimum total load (sum of all 8 channels) required to compute a
  /// meaningful centroid. Below this threshold the foot is considered to be
  /// in swing phase or not loaded, and the centroid is undefined.
  static const double minimumLoadThreshold = 5.0;

  /// Canonical zone centre coordinates in normalized (0–1) foot-silhouette
  /// space, indexed by [SensorZone.values] order. These are the exact same
  /// (x, y) values used in [FootPressureMap._ZonePlacement].
  static const List<double> _zoneX = <double>[
    0.57, // heelMedial  (medial = big-toe side = right of the map)
    0.43, // heelLateral
    0.36, // midfootLateral
    0.57, // mth1
    0.47, // mth2_3
    0.31, // mth5
    0.64, // bigToe
    0.39, // toes2_4
  ];

  static const List<double> _zoneY = <double>[
    0.82, // heelMedial
    0.82, // heelLateral
    0.58, // midfootLateral
    0.40, // mth1
    0.32, // mth2_3
    0.39, // mth5
    0.13, // bigToe
    0.15, // toes2_4
  ];

  /// Expose zone coordinates for widgets that need to share the same
  /// coordinate system (e.g. trajectory overlay painters).
  static double zoneX(SensorZone zone) => _zoneX[zone.index];
  static double zoneY(SensorZone zone) => _zoneY[zone.index];

  /// Calculates the Centre-of-Load for a single frame.
  ///
  /// Returns `null` when:
  /// - The frame is null.
  /// - Total load across all 8 zones is below [minimumLoadThreshold].
  /// - Any load value is NaN or negative (treated as invalid).
  CentreOfLoadPoint? computeForFrame(SensorFrame frame) {
    var totalLoad = 0.0;
    var weightedX = 0.0;
    var weightedY = 0.0;

    for (var i = 0; i < SensorZone.values.length; i++) {
      final load = frame.loads[i];
      // Guard against NaN or negative values.
      if (!load.isFinite || load < 0) return null;
      totalLoad += load;
      weightedX += load * _zoneX[i];
      weightedY += load * _zoneY[i];
    }

    if (totalLoad < minimumLoadThreshold) return null;

    return CentreOfLoadPoint(
      x: weightedX / totalLoad,
      y: weightedY / totalLoad,
      timestamp: frame.timestamp,
      sequence: frame.sequence,
      totalLoad: totalLoad,
    );
  }

  /// Calculates the full CoL trajectory for a list of frames.
  ///
  /// Frames below the load threshold are counted as swing-phase frames
  /// and excluded from the trajectory points. The returned trajectory
  /// preserves the original chronological order and timestamp association.
  CentreOfLoadTrajectory computeTrajectory(List<SensorFrame> frames) {
    if (frames.isEmpty) {
      return const CentreOfLoadTrajectory(
        points: <CentreOfLoadPoint>[],
        totalFrames: 0,
        stanceFrames: 0,
        swingFrames: 0,
      );
    }

    final points = <CentreOfLoadPoint>[];
    var swingCount = 0;

    for (final frame in frames) {
      final point = computeForFrame(frame);
      if (point != null) {
        points.add(point);
      } else {
        swingCount++;
      }
    }

    return CentreOfLoadTrajectory(
      points: List<CentreOfLoadPoint>.unmodifiable(points),
      totalFrames: frames.length,
      stanceFrames: points.length,
      swingFrames: swingCount,
    );
  }

  /// Extracts per-cycle CoL trajectories for detected gait cycles.
  ///
  /// Each [DetectedGaitCycle] defines a time window (startOffsetMs..endOffsetMs)
  /// relative to the first frame's timestamp. Frames within that window whose
  /// total load exceeds the threshold are included in the cycle's trajectory.
  ///
  /// Returns an empty list if fewer than 3 cycles exist (matching the
  /// existing `isSuitableForPatternComparison` requirement) or if frames
  /// are empty.
  List<CycleTrajectory> computeCycleTrajectories({
    required List<SensorFrame> frames,
    required List<DetectedGaitCycle> cycles,
  }) {
    if (frames.isEmpty || cycles.length < 3) {
      return const <CycleTrajectory>[];
    }

    final sessionStart = frames.first.timestamp;
    final trajectories = <CycleTrajectory>[];

    for (var ci = 0; ci < cycles.length; ci++) {
      final cycle = cycles[ci];
      final cyclePoints = <CentreOfLoadPoint>[];

      for (final frame in frames) {
        final offsetMs = frame.timestamp
            .difference(sessionStart)
            .inMilliseconds;
        if (offsetMs < cycle.startOffsetMs) continue;
        if (offsetMs > cycle.endOffsetMs) break;

        final point = computeForFrame(frame);
        if (point != null) {
          cyclePoints.add(point);
        }
      }

      trajectories.add(
        CycleTrajectory(
          cycleIndex: ci,
          points: List<CentreOfLoadPoint>.unmodifiable(cyclePoints),
          startOffsetMs: cycle.startOffsetMs,
          endOffsetMs: cycle.endOffsetMs,
        ),
      );
    }

    return List<CycleTrajectory>.unmodifiable(trajectories);
  }

  /// Computes a cycle-averaged CoL trajectory by time-normalizing each
  /// cycle's stance phase into [segmentCount] equal segments and averaging
  /// the centroid positions across all cycles at each segment.
  ///
  /// This is mathematically justified only when at least 3 complete cycles
  /// with sufficient CoL points exist. Returns `null` otherwise.
  ///
  /// The original per-cycle data is not modified; this produces a new
  /// averaged representation for display purposes.
  List<CentreOfLoadPoint>? computeAveragedCycleTrajectory({
    required List<SensorFrame> frames,
    required List<DetectedGaitCycle> cycles,
    int segmentCount = 20,
  }) {
    if (segmentCount < 2) {
      throw ArgumentError.value(segmentCount, 'segmentCount');
    }
    final cycleTrajectories = computeCycleTrajectories(
      frames: frames,
      cycles: cycles,
    );

    // Filter to cycles that have enough points for meaningful averaging.
    final usable = cycleTrajectories
        .where(
          (ct) =>
              ct.points.length >= (segmentCount ~/ 2).clamp(2, 1000000) &&
              List.generate(
                ct.points.length - 1,
                (i) => ct.points[i + 1].timestamp
                    .difference(ct.points[i].timestamp)
                    .inMilliseconds,
              ).every((gap) => gap > 0 && gap <= 100),
        )
        .toList(growable: false);

    if (usable.length < 3) return null;

    final averagedPoints = <CentreOfLoadPoint>[];

    for (var seg = 0; seg < segmentCount; seg++) {
      var sumX = 0.0;
      var sumY = 0.0;
      var sumLoad = 0.0;
      var count = 0;

      for (final ct in usable) {
        final first = ct.points.first.timestamp;
        final span = ct.points.last.timestamp.difference(first).inMicroseconds;
        final target = first.add(
          Duration(microseconds: (span * seg / (segmentCount - 1)).round()),
        );
        var right = 1;
        while (right < ct.points.length - 1 &&
            ct.points[right].timestamp.isBefore(target)) {
          right++;
        }
        final a = ct.points[right - 1];
        final b = ct.points[right];
        final dt = b.timestamp.difference(a.timestamp).inMicroseconds;
        final fraction = dt <= 0
            ? 0.0
            : (target.difference(a.timestamp).inMicroseconds / dt).clamp(
                0.0,
                1.0,
              );
        sumX += a.x + (b.x - a.x) * fraction;
        sumY += a.y + (b.y - a.y) * fraction;
        sumLoad += a.totalLoad + (b.totalLoad - a.totalLoad) * fraction;
        count++;
      }

      if (count > 0) {
        averagedPoints.add(
          CentreOfLoadPoint(
            x: sumX / count,
            y: sumY / count,
            // Representative time on the first usable cycle's valid-load span.
            timestamp: usable.first.points.first.timestamp.add(
              Duration(
                microseconds:
                    (usable.first.points.last.timestamp
                                .difference(usable.first.points.first.timestamp)
                                .inMicroseconds *
                            seg /
                            (segmentCount - 1))
                        .round(),
              ),
            ),
            sequence: seg,
            totalLoad: sumLoad / count,
          ),
        );
      }
    }

    return averagedPoints.length >= 2
        ? List<CentreOfLoadPoint>.unmodifiable(averagedPoints)
        : null;
  }
}
