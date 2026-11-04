import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  test('simulator produces bounded eight-zone heel-to-toe waveform', () {
    final source = SimulatedSensorDataSource();
    final heelStrike = source.frameAt(
      const Duration(milliseconds: 130),
      sequence: 1,
    );
    final toeOff = source.frameAt(
      const Duration(milliseconds: 910),
      sequence: 9,
    );

    expect(heelStrike.loads, hasLength(SensorZone.values.length));
    expect(
      heelStrike.loads.every((value) => value >= 0 && value <= 100),
      isTrue,
    );
    expect(toeOff.loads.every((value) => value >= 0 && value <= 100), isTrue);
    expect(
      heelStrike.valueFor(SensorZone.heelLateral),
      greaterThan(heelStrike.valueFor(SensorZone.bigToe)),
    );
    expect(
      toeOff.valueFor(SensorZone.bigToe),
      greaterThan(toeOff.valueFor(SensorZone.heelLateral)),
    );
  });

  test('simulator defaults to 20 ms interval and 50 Hz target frequency', () {
    final source = SimulatedSensorDataSource();
    expect(source.sampleInterval, const Duration(milliseconds: 20));
    expect(source.targetFrequencyHz, 50.0);
  });

  test('simulator stream emits monotonic timestamps and sequences', () async {
    final source = SimulatedSensorDataSource();
    final receivedFrames = <dynamic>[];
    final sub = source.frames.listen((frame) {
      receivedFrames.add(frame);
    });

    await source.start();
    // Allow 100 ms of streaming (~5 frames at 20 ms)
    await Future<void>.delayed(const Duration(milliseconds: 110));
    await source.stop();
    await sub.cancel();

    expect(receivedFrames.length, greaterThanOrEqualTo(4));
    for (var i = 1; i < receivedFrames.length; i++) {
      expect(receivedFrames[i].sequence, greaterThan(receivedFrames[i - 1].sequence));
      expect(
        receivedFrames[i].timestamp.isAfter(receivedFrames[i - 1].timestamp) ||
            receivedFrames[i].timestamp.isAtSameMomentAs(receivedFrames[i - 1].timestamp),
        isTrue,
      );
    }
  });
}
