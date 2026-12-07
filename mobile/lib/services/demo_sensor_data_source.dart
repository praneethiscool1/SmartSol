import '../models/sensor_frame.dart';
import '../models/walking_session.dart';
import 'analytics_service.dart';
import 'simulated_sensor_data_source.dart';

const exampleScenarioKey = 'built-in-example';

Future<WalkingSession> buildExampleSession({bool alternate = false}) async {
  const duration = Duration(seconds: 24);
  final startedAt = DateTime.utc(2000, 1, 1, alternate ? 1 : 0);
  final frames = List<SensorFrame>.unmodifiable(
    List.generate(duration.inMilliseconds ~/ 20, (sequence) {
      final elapsed = Duration(milliseconds: sequence * 20);
      final frame = SimulatedSensorDataSource.calculateWaveformFrame(
        elapsed,
        sequence: sequence,
        timestamp: startedAt.add(elapsed),
      );
      return alternate
          ? DemoSensorDataSource.transform(frame, DemoScenario.forefoot)
          : frame;
    }),
  );
  final metrics = await const AnalyticsService().calculateAsync(
    frames: frames,
    activeDuration: duration,
  );
  return WalkingSession(
    id: null,
    startedAt: startedAt,
    endedAt: startedAt.add(duration),
    activeDuration: duration,
    isSimulated: true,
    frames: frames,
    metrics: metrics,
    context: const {'scenario': exampleScenarioKey},
  );
}

enum DemoScenario {
  steady('Steady walking', 'Even-paced steps that roll from heel to toe.'),
  slower(
    'Slow walking',
    'The same walking pattern with more time between steps.',
  ),
  forefoot(
    'More pressure at the front',
    'Puts more pressure on the ball of the foot and toes.',
  ),
  gaps(
    'Packet gaps',
    'Drops one in ten generated frames to test quality checks.',
  ),
  saturation(
    'Saturated channel',
    'Holds one channel at its maximum to test quality checks.',
  );

  const DemoScenario(this.label, this.description);
  final String label;
  final String description;

  static const walkingChoices = [steady, slower, forefoot];
}

/// Every scenario remains simulated; no clinical condition is represented.
class DemoSensorDataSource extends SimulatedSensorDataSource {
  DemoScenario scenario = DemoScenario.steady;
  @override
  Stream<SensorFrame> get frames => super.frames
      .where(
        (frame) => scenario != DemoScenario.gaps || frame.sequence % 10 != 9,
      )
      .map((frame) => transform(frame, scenario));

  static SensorFrame transform(SensorFrame frame, DemoScenario scenario) {
    var loads = List<double>.of(frame.loads);
    if (scenario == DemoScenario.slower) {
      final elapsed =
          frame.generationElapsed ??
          Duration(milliseconds: frame.sequence * 20);
      loads = SimulatedSensorDataSource.calculateWaveformFrame(
        Duration(microseconds: (elapsed.inMicroseconds * 0.75).round()),
      ).loads;
    }
    if (scenario == DemoScenario.forefoot) {
      for (var i = 3; i < 8; i++) {
        loads[i] = (loads[i] * 1.2).clamp(0, 100);
      }
    }
    if (scenario == DemoScenario.saturation) loads[0] = 100;
    return SensorFrame(
      timestamp: frame.timestamp,
      sequence: frame.sequence,
      loads: loads,
      isSimulated: true,
      generationElapsed: frame.generationElapsed,
      scheduledTick: frame.scheduledTick,
      receivedAt: frame.receivedAt,
    );
  }
}
