import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/personal_baseline.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/personal_baseline_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  test(
    'requires repeated valid sessions before establishing a demo baseline',
    () {
      final sessions = List<WalkingSession>.generate(5, _session);
      final baseline = const PersonalBaselineService().build(
        sessions,
        isSimulated: true,
      );

      expect(baseline.isEstablished, isTrue);
      expect(baseline.isSimulatedReference, isTrue);
      expect(baseline.metrics['Mean load index']?.sessionCount, 5);
    },
  );

  test('does not use an isolated short recording in a personal baseline', () {
    final short = _session(0, frameCount: 10);
    final baseline = const PersonalBaselineService().build(<WalkingSession>[
      short,
    ], isSimulated: true);

    expect(baseline.sessionCount, 0);
    expect(baseline.isEstablished, isFalse);
  });

  test('does not compare a session until five valid prior sessions exist', () {
    final service = const PersonalBaselineService();
    final candidate = _session(5);

    final notReady = service.compareMeanLoad(
      candidate,
      List<WalkingSession>.generate(4, _session),
    );
    final established = service.compareMeanLoad(
      candidate,
      List<WalkingSession>.generate(5, _session),
    );

    expect(notReady, isNull);
    expect(established, isNotNull);
    expect(established!.baseline.sessionCount, 5);
  });
  test(
    'saved progress includes the selected recording but comparison excludes it',
    () {
      const service = PersonalBaselineService();
      final first = _session(0, context: const {'footwear': 'Barefoot'});
      final newer = _session(4, context: const {'scenario': 'steady'});
      final otherDemo = _session(5, context: const {'scenario': 'slower'});
      final short = _session(6, frameCount: 10);
      final history = [
        first,
        _session(1),
        _session(2),
        _session(3),
        newer,
        otherDemo,
        short,
      ];

      expect(service.progressFor(first, [first]).sessionCount, 1);
      expect(service.compareMeanLoad(first, [first]), isNull);
      expect(service.progressFor(newer, history).sessionCount, 5);
      expect(service.compareMeanLoad(newer, history), isNull);
      expect(service.progressFor(otherDemo, history).sessionCount, 1);
    },
  );

  test('future sessions cannot establish a historical reference', () {
    const service = PersonalBaselineService();
    expect(
      service.compareMeanLoad(_session(0), List.generate(6, _session)),
      isNull,
    );
    final candidate = _session(5);
    final comparison = service.compareMeanLoad(
      candidate,
      List.generate(9, _session),
    );
    expect(comparison!.baseline.sessionCount, 5);
  });

  test('each metric requires five contributing reference sessions', () {
    const baseline = PersonalBaseline(
      sessionCount: 5,
      requiredSessionCount: 5,
      isSimulatedReference: true,
      metrics: {
        'Cadence estimate': BaselineMetric(
          name: 'Cadence estimate',
          mean: 100,
          standardDeviation: 2,
          sessionCount: 1,
        ),
      },
    );
    expect(
      const PersonalBaselineService().compareValueWithBaseline(
        120,
        'Cadence estimate',
        baseline,
      ),
      isNull,
    );
  });

  test('an unusual single session does not establish persistent deviation', () {
    const baseline = PersonalBaseline(
      sessionCount: 5,
      requiredSessionCount: 5,
      isSimulatedReference: true,
      metrics: {
        'Mean load index': BaselineMetric(
          name: 'Mean load index',
          mean: 20,
          standardDeviation: 2,
          sessionCount: 5,
        ),
      },
    );
    final comparison = const PersonalBaselineService().compareValueWithBaseline(
      40,
      'Mean load index',
      baseline,
    )!;
    expect(comparison.isUnusualComparedWithBaseline, isTrue);
    expect(comparison.isPersistentDeviationCandidate, isFalse);
  });
}

WalkingSession _session(
  int sessionNumber, {
  int frameCount = 85,
  Map<String, String> context = const {},
}) {
  final source = SimulatedSensorDataSource();
  final startedAt = DateTime(
    2026,
    11,
    1,
    10,
  ).add(Duration(days: sessionNumber));
  final frames = List<SensorFrame>.generate(frameCount, (index) {
    final sample = source.frameAt(
      Duration(milliseconds: index * 100),
      sequence: index + sessionNumber,
    );
    return SensorFrame(
      timestamp: startedAt.add(Duration(milliseconds: index * 100)),
      sequence: index,
      loads: sample.loads,
    );
  });
  return WalkingSession(
    id: sessionNumber + 1,
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(milliseconds: frameCount * 100)),
    activeDuration: Duration(milliseconds: frameCount * 100),
    isSimulated: true,
    context: context,
    frames: frames,
    metrics: const AnalyticsService().calculate(
      frames: frames,
      activeDuration: Duration(milliseconds: frameCount * 100),
    ),
  );
}
