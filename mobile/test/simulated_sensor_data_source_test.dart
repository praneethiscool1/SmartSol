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
}
