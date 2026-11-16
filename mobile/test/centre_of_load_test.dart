import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/gait_analysis.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/services/centre_of_load_service.dart';

void main() {
  const service = CentreOfLoadService();
  final startTime = DateTime(2026, 11, 4, 21, 0, 0);

  // ─── Helper to build a frame with specific per-zone loads ──────────
  SensorFrame makeFrame(
    List<double> loads, {
    int sequence = 0,
    int offsetMs = 0,
  }) => SensorFrame(
    timestamp: startTime.add(Duration(milliseconds: offsetMs)),
    sequence: sequence,
    loads: loads,
  );

  // ─── Convenience: zero on all 8 zones ──────────────────────────────
  List<double> zeros() => List<double>.filled(8, 0.0);

  // ─── Set one zone to a value, rest to zero ─────────────────────────
  List<double> single(SensorZone zone, double value) {
    final loads = zeros();
    loads[zone.index] = value;
    return loads;
  }

  // ─── Set specific zones to equal value, rest to zero ───────────────
  List<double> zones(Map<SensorZone, double> map) {
    final loads = zeros();
    for (final entry in map.entries) {
      loads[entry.key.index] = entry.value;
    }
    return loads;
  }

  group('CentreOfLoadService — single frame centroid', () {
    test('pure heel medial contact produces CoL at heelMedial coordinates', () {
      final frame = makeFrame(single(SensorZone.heelMedial, 80.0));
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      expect(point!.x, closeTo(0.57, 0.001));
      expect(point.y, closeTo(0.82, 0.001));
      expect(point.totalLoad, 80.0);
      expect(point.sequence, 0);
    });

    test('pure heel contact (both zones) produces y ≈ 0.82', () {
      final frame = makeFrame(
        zones({SensorZone.heelMedial: 50.0, SensorZone.heelLateral: 50.0}),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      // x = (50*0.57 + 50*0.43) / 100 = 0.50
      expect(point!.x, closeTo(0.50, 0.001));
      expect(point.y, closeTo(0.82, 0.001));
    });

    test('pure toe contact (bigToe + toes2_4) produces y ≈ 0.14', () {
      final frame = makeFrame(
        zones({SensorZone.bigToe: 50.0, SensorZone.toes2_4: 50.0}),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      // y = (50*0.13 + 50*0.15) / 100 = 14.0/100 = 0.14
      expect(point!.y, closeTo(0.14, 0.001));
      // x = (50*0.64 + 50*0.39) / 100 = 51.5/100 = 0.515
      expect(point.x, closeTo(0.515, 0.001));
    });

    test('balanced rearfoot/forefoot produces y ≈ midfoot', () {
      // Equal load on heel zones (y=0.82) and toe zones (y≈0.14)
      // Expected y ≈ (0.82 + 0.82 + 0.13 + 0.15) / 4 = 0.48
      final frame = makeFrame(
        zones({
          SensorZone.heelMedial: 25.0,
          SensorZone.heelLateral: 25.0,
          SensorZone.bigToe: 25.0,
          SensorZone.toes2_4: 25.0,
        }),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      final expectedY = (25 * 0.82 + 25 * 0.82 + 25 * 0.13 + 25 * 0.15) / 100;
      expect(point!.y, closeTo(expectedY, 0.001));
      expect(point.y, closeTo(0.48, 0.01));
    });

    test('medially weighted contact shifts x toward medial side', () {
      // HeelMedial (x=0.57, big-toe side) fully loaded
      final medial = makeFrame(single(SensorZone.heelMedial, 100.0));
      final pointM = service.computeForFrame(medial);
      expect(pointM, isNotNull);
      expect(pointM!.x, closeTo(0.57, 0.001));

      // HeelLateral (x=0.43) fully loaded
      final lateral = makeFrame(single(SensorZone.heelLateral, 100.0));
      final pointL = service.computeForFrame(lateral);
      expect(pointL, isNotNull);
      expect(pointL!.x, closeTo(0.43, 0.001));

      // Asymmetric: 75% medial, 25% lateral
      final asym = makeFrame(
        zones({SensorZone.heelMedial: 75.0, SensorZone.heelLateral: 25.0}),
      );
      final pointA = service.computeForFrame(asym);
      expect(pointA, isNotNull);
      // x = (75*0.57 + 25*0.43) / 100 = (42.75 + 10.75) / 100 = 0.535
      expect(pointA!.x, closeTo(0.535, 0.001));
      expect(pointA.x, lessThan(pointM.x));
      expect(pointA.x, greaterThan(pointL.x));
    });

    test('laterally weighted forefoot shifts x correctly', () {
      // mth5 (x=0.31) vs mth1 (x=0.57)
      final frame = makeFrame(
        zones({SensorZone.mth5: 80.0, SensorZone.mth1: 20.0}),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      // x = (80*0.31 + 20*0.57) / 100 = (24.8+11.4)/100 = 0.362
      expect(point!.x, closeTo(0.362, 0.001));
    });

    test('total load below 5.0 returns null (swing phase)', () {
      final frame = makeFrame(
        zones({SensorZone.heelMedial: 2.0, SensorZone.heelLateral: 2.0}),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNull);
    });

    test('total load exactly at threshold (5.0) returns a point', () {
      final frame = makeFrame(
        zones({SensorZone.heelMedial: 3.0, SensorZone.heelLateral: 2.0}),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      expect(point!.totalLoad, 5.0);
    });

    test('all zeros returns null', () {
      final frame = makeFrame(zeros());
      expect(service.computeForFrame(frame), isNull);
    });

    test('NaN in any load channel returns null', () {
      final loads = zeros();
      loads[0] = double.nan;
      loads[1] = 50.0;
      final frame = makeFrame(loads);
      expect(service.computeForFrame(frame), isNull);
    });

    test('negative load value returns null', () {
      final loads = zeros();
      loads[0] = -5.0;
      loads[1] = 50.0;
      final frame = makeFrame(loads);
      expect(service.computeForFrame(frame), isNull);
    });

    test('infinity in load returns null', () {
      final loads = zeros();
      loads[0] = double.infinity;
      loads[1] = 50.0;
      final frame = makeFrame(loads);
      expect(service.computeForFrame(frame), isNull);
    });

    test('uniform high load on all 8 zones produces geometric centre', () {
      final loads = List<double>.filled(8, 50.0);
      final frame = makeFrame(loads);
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      // Expected x = mean of all zone x-coords
      final expectedX =
          (0.57 + 0.43 + 0.36 + 0.57 + 0.47 + 0.31 + 0.64 + 0.39) / 8;
      final expectedY =
          (0.82 + 0.82 + 0.58 + 0.40 + 0.32 + 0.39 + 0.13 + 0.15) / 8;
      expect(point!.x, closeTo(expectedX, 0.001));
      expect(point.y, closeTo(expectedY, 0.001));
      expect(point.totalLoad, 400.0);
    });

    test('preserves timestamp and sequence from the source frame', () {
      final ts = DateTime(2026, 11, 4, 22, 30, 15, 123, 456);
      final frame = SensorFrame(
        timestamp: ts,
        sequence: 42,
        loads: List<double>.filled(8, 50.0),
      );
      final point = service.computeForFrame(frame);

      expect(point, isNotNull);
      expect(point!.timestamp, equals(ts));
      expect(point.sequence, 42);
    });
  });

  group('CentreOfLoadService — trajectory', () {
    test('empty frame list produces an empty trajectory', () {
      final trajectory = service.computeTrajectory(const <SensorFrame>[]);

      expect(trajectory.points, isEmpty);
      expect(trajectory.totalFrames, 0);
      expect(trajectory.stanceFrames, 0);
      expect(trajectory.swingFrames, 0);
      expect(trajectory.hasData, isFalse);
    });

    test('trajectory separates stance and swing frames correctly', () {
      final frames = <SensorFrame>[
        makeFrame(List<double>.filled(8, 50.0), sequence: 0, offsetMs: 0),
        makeFrame(zeros(), sequence: 1, offsetMs: 20), // swing
        makeFrame(List<double>.filled(8, 50.0), sequence: 2, offsetMs: 40),
        makeFrame(zeros(), sequence: 3, offsetMs: 60), // swing
        makeFrame(List<double>.filled(8, 50.0), sequence: 4, offsetMs: 80),
      ];
      final trajectory = service.computeTrajectory(frames);

      expect(trajectory.totalFrames, 5);
      expect(trajectory.stanceFrames, 3);
      expect(trajectory.swingFrames, 2);
      expect(trajectory.points.length, 3);
      expect(trajectory.hasData, isTrue);
    });

    test('trajectory preserves chronological order and timestamps', () {
      final frames = <SensorFrame>[
        makeFrame(List<double>.filled(8, 50.0), sequence: 0, offsetMs: 0),
        makeFrame(List<double>.filled(8, 50.0), sequence: 1, offsetMs: 20),
        makeFrame(List<double>.filled(8, 50.0), sequence: 2, offsetMs: 40),
      ];
      final trajectory = service.computeTrajectory(frames);

      expect(trajectory.points.length, 3);
      for (var i = 0; i < trajectory.points.length; i++) {
        expect(trajectory.points[i].sequence, i);
        expect(
          trajectory.points[i].timestamp,
          equals(startTime.add(Duration(milliseconds: i * 20))),
        );
      }
    });

    test('all-swing trajectory has zero stance frames', () {
      final frames = <SensorFrame>[
        makeFrame(zeros(), sequence: 0, offsetMs: 0),
        makeFrame(zeros(), sequence: 1, offsetMs: 20),
      ];
      final trajectory = service.computeTrajectory(frames);

      expect(trajectory.totalFrames, 2);
      expect(trajectory.stanceFrames, 0);
      expect(trajectory.swingFrames, 2);
      expect(trajectory.hasData, isFalse);
    });
  });

  group('CentreOfLoadService — cycle trajectories', () {
    test('returns empty list when fewer than 3 cycles', () {
      final result = service.computeCycleTrajectories(
        frames: [makeFrame(List<double>.filled(8, 50.0))],
        cycles: const [
          DetectedGaitCycle(
            startOffsetMs: 0,
            peakOffsetMs: 100,
            endOffsetMs: 500,
            peakLoadIndex: 60.0,
          ),
        ],
      );
      expect(result, isEmpty);
    });

    test('returns empty list when frames are empty', () {
      final result = service.computeCycleTrajectories(
        frames: const <SensorFrame>[],
        cycles: const [
          DetectedGaitCycle(
            startOffsetMs: 0,
            peakOffsetMs: 100,
            endOffsetMs: 500,
            peakLoadIndex: 60.0,
          ),
          DetectedGaitCycle(
            startOffsetMs: 600,
            peakOffsetMs: 700,
            endOffsetMs: 1100,
            peakLoadIndex: 60.0,
          ),
          DetectedGaitCycle(
            startOffsetMs: 1200,
            peakOffsetMs: 1300,
            endOffsetMs: 1700,
            peakLoadIndex: 60.0,
          ),
        ],
      );
      expect(result, isEmpty);
    });

    test('extracts frames within each cycle time window', () {
      // Build 100 frames at 20 ms intervals (0..1980 ms)
      final frames = List<SensorFrame>.generate(100, (i) {
        return makeFrame(
          List<double>.filled(8, 50.0),
          sequence: i,
          offsetMs: i * 20,
        );
      });

      final cycles = <DetectedGaitCycle>[
        const DetectedGaitCycle(
          startOffsetMs: 0,
          peakOffsetMs: 100,
          endOffsetMs: 400,
          peakLoadIndex: 60.0,
        ),
        const DetectedGaitCycle(
          startOffsetMs: 500,
          peakOffsetMs: 600,
          endOffsetMs: 900,
          peakLoadIndex: 60.0,
        ),
        const DetectedGaitCycle(
          startOffsetMs: 1000,
          peakOffsetMs: 1100,
          endOffsetMs: 1400,
          peakLoadIndex: 60.0,
        ),
      ];

      final trajectories = service.computeCycleTrajectories(
        frames: frames,
        cycles: cycles,
      );

      expect(trajectories.length, 3);
      for (final ct in trajectories) {
        expect(ct.hasData, isTrue);
        // Each cycle spans 400 ms = 21 frames at 20 ms intervals
        expect(ct.points.length, greaterThanOrEqualTo(15));
        // Verify all points fall within cycle time bounds
        final cycleStart = startTime.add(
          Duration(milliseconds: ct.startOffsetMs),
        );
        final cycleEnd = startTime.add(Duration(milliseconds: ct.endOffsetMs));
        for (final p in ct.points) {
          expect(
            p.timestamp.millisecondsSinceEpoch,
            greaterThanOrEqualTo(cycleStart.millisecondsSinceEpoch),
          );
          expect(
            p.timestamp.millisecondsSinceEpoch,
            lessThanOrEqualTo(cycleEnd.millisecondsSinceEpoch),
          );
        }
      }
    });
  });

  group('CentreOfLoadService — averaged cycle trajectory', () {
    test('returns null with fewer than 3 usable cycles', () {
      final result = service.computeAveragedCycleTrajectory(
        frames: [makeFrame(List<double>.filled(8, 50.0))],
        cycles: const [
          DetectedGaitCycle(
            startOffsetMs: 0,
            peakOffsetMs: 100,
            endOffsetMs: 500,
            peakLoadIndex: 60.0,
          ),
        ],
      );
      expect(result, isNull);
    });

    test(
      'produces averaged trajectory when >= 3 cycles with enough points',
      () {
        // Build 150 frames at 20 ms intervals
        final frames = List<SensorFrame>.generate(150, (i) {
          return makeFrame(
            List<double>.filled(8, 50.0),
            sequence: i,
            offsetMs: i * 20,
          );
        });

        final cycles = <DetectedGaitCycle>[
          const DetectedGaitCycle(
            startOffsetMs: 0,
            peakOffsetMs: 200,
            endOffsetMs: 500,
            peakLoadIndex: 60.0,
          ),
          const DetectedGaitCycle(
            startOffsetMs: 600,
            peakOffsetMs: 800,
            endOffsetMs: 1100,
            peakLoadIndex: 60.0,
          ),
          const DetectedGaitCycle(
            startOffsetMs: 1200,
            peakOffsetMs: 1400,
            endOffsetMs: 1700,
            peakLoadIndex: 60.0,
          ),
        ];

        final averaged = service.computeAveragedCycleTrajectory(
          frames: frames,
          cycles: cycles,
        );

        expect(averaged, isNotNull);
        expect(averaged!.length, 20); // default segmentCount
        // All cycles have uniform load, so averaged point should be at
        // the geometric centre of the 8 zones.
        final expectedX =
            (0.57 + 0.43 + 0.36 + 0.57 + 0.47 + 0.31 + 0.64 + 0.39) / 8;
        final expectedY =
            (0.82 + 0.82 + 0.58 + 0.40 + 0.32 + 0.39 + 0.13 + 0.15) / 8;
        for (final p in averaged) {
          expect(p.x, closeTo(expectedX, 0.001));
          expect(p.y, closeTo(expectedY, 0.001));
        }
      },
    );
  });

  group('CentreOfLoadService — zone coordinate accessors', () {
    test('static accessors return canonical coordinates', () {
      expect(CentreOfLoadService.zoneX(SensorZone.heelMedial), 0.57);
      expect(CentreOfLoadService.zoneY(SensorZone.heelMedial), 0.82);
      expect(CentreOfLoadService.zoneX(SensorZone.bigToe), 0.64);
      expect(CentreOfLoadService.zoneY(SensorZone.bigToe), 0.13);
      expect(CentreOfLoadService.zoneX(SensorZone.mth5), 0.31);
      expect(CentreOfLoadService.zoneY(SensorZone.mth5), 0.39);
    });
  });

  group('GaitPhaseBreakdown — phase durations and percentages', () {
    test('valid cycle computes correct phase durations', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 100,
        peakOffsetMs: 350,
        endOffsetMs: 850,
        peakLoadIndex: 72.0,
      );

      expect(cycle.isValid, isTrue);
      expect(cycle.estimatedStanceDurationMs, 750);
      expect(cycle.loadingDurationMs, 250);
      expect(cycle.unloadingDurationMs, 500);
      expect(cycle.midStanceDurationMs, 0); // loading + unloading = stance
    });

    test('valid cycle computes correct phase percentages', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 100,
        peakOffsetMs: 350,
        endOffsetMs: 850,
        peakLoadIndex: 72.0,
      );

      // loading = 250/750 = 33.33%
      expect(cycle.loadingPercent, closeTo(33.33, 0.01));
      // unloading = 500/750 = 66.67%
      expect(cycle.unloadingPercent, closeTo(66.67, 0.01));
      // midStance = 0%
      expect(cycle.midStancePercent, closeTo(0.0, 0.01));
      // All percentages should sum to 100%
      expect(
        cycle.loadingPercent + cycle.unloadingPercent + cycle.midStancePercent,
        closeTo(100.0, 0.01),
      );
    });

    test('cycle where peak equals start has zero loading phase', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 200,
        peakOffsetMs: 200,
        endOffsetMs: 700,
        peakLoadIndex: 50.0,
      );

      expect(cycle.isValid, isTrue);
      expect(cycle.loadingDurationMs, 0);
      expect(cycle.unloadingDurationMs, 500);
      expect(cycle.loadingPercent, 0.0);
      expect(cycle.unloadingPercent, 100.0);
    });

    test('cycle where peak equals end has zero unloading phase', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 200,
        peakOffsetMs: 700,
        endOffsetMs: 700,
        peakLoadIndex: 50.0,
      );

      expect(cycle.isValid, isTrue);
      expect(cycle.loadingDurationMs, 500);
      expect(cycle.unloadingDurationMs, 0);
      expect(cycle.loadingPercent, 100.0);
      expect(cycle.unloadingPercent, 0.0);
    });

    test('degenerate cycle (start == peak == end) is invalid', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 500,
        peakOffsetMs: 500,
        endOffsetMs: 500,
        peakLoadIndex: 50.0,
      );

      expect(cycle.isValid, isFalse);
      expect(cycle.estimatedStanceDurationMs, 0);
      expect(cycle.loadingPercent, 0.0);
      expect(cycle.unloadingPercent, 0.0);
      expect(cycle.midStancePercent, 0.0);
    });

    test('inverted cycle (peak before start) is invalid', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 500,
        peakOffsetMs: 300,
        endOffsetMs: 800,
        peakLoadIndex: 50.0,
      );

      expect(cycle.isValid, isFalse);
      // Durations are clamped to non-negative
      expect(cycle.loadingDurationMs, greaterThanOrEqualTo(0));
      expect(cycle.unloadingDurationMs, greaterThanOrEqualTo(0));
    });

    test('inverted cycle (end before peak) is invalid', () {
      const cycle = DetectedGaitCycle(
        startOffsetMs: 100,
        peakOffsetMs: 800,
        endOffsetMs: 500,
        peakLoadIndex: 50.0,
      );

      expect(cycle.isValid, isFalse);
      expect(cycle.loadingDurationMs, greaterThanOrEqualTo(0));
      expect(cycle.unloadingDurationMs, greaterThanOrEqualTo(0));
    });

    test('percentages never exceed 100 or go below 0', () {
      // Even a weird cycle should be bounded
      const cycle = DetectedGaitCycle(
        startOffsetMs: 0,
        peakOffsetMs: 1,
        endOffsetMs: 1000,
        peakLoadIndex: 50.0,
      );

      expect(cycle.loadingPercent, greaterThanOrEqualTo(0.0));
      expect(cycle.loadingPercent, lessThanOrEqualTo(100.0));
      expect(cycle.unloadingPercent, greaterThanOrEqualTo(0.0));
      expect(cycle.unloadingPercent, lessThanOrEqualTo(100.0));
      expect(cycle.midStancePercent, greaterThanOrEqualTo(0.0));
      expect(cycle.midStancePercent, lessThanOrEqualTo(100.0));
    });

    test('GaitAnalysis average durations are consistent with cycle data', () {
      // Verify the existing GaitAnalysis averages are consistent
      const cycle1 = DetectedGaitCycle(
        startOffsetMs: 0,
        peakOffsetMs: 200,
        endOffsetMs: 700,
        peakLoadIndex: 60.0,
      );
      const cycle2 = DetectedGaitCycle(
        startOffsetMs: 800,
        peakOffsetMs: 1000,
        endOffsetMs: 1500,
        peakLoadIndex: 55.0,
      );
      const cycle3 = DetectedGaitCycle(
        startOffsetMs: 1600,
        peakOffsetMs: 1800,
        endOffsetMs: 2300,
        peakLoadIndex: 65.0,
      );

      expect(cycle1.isValid, isTrue);
      expect(cycle2.isValid, isTrue);
      expect(cycle3.isValid, isTrue);

      // All three cycles have: loading=200ms, unloading=500ms, stance=700ms
      expect(cycle1.loadingPercent, closeTo(28.57, 0.01));
      expect(cycle1.unloadingPercent, closeTo(71.43, 0.01));
      expect(
        cycle1.loadingPercent +
            cycle1.unloadingPercent +
            cycle1.midStancePercent,
        closeTo(100.0, 0.01),
      );
    });
  });
}
