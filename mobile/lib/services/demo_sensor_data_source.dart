import '../models/sensor_frame.dart';
import 'simulated_sensor_data_source.dart';

enum DemoScenario {
  steady('Steady demo', 'A repeatable heel-to-toe waveform.'),
  slower('Slower rhythm', 'A synthetic slower stride, not a diagnosis.'),
  forefoot('Forefoot emphasis', 'Artificially increases forefoot indices.'),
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
