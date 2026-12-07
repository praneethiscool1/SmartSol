import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/utils/report_presentation.dart';

void main() {
  test(
    'report text replaces device and legacy zone names without changing values',
    () {
      expect(
        useWalkingReportZoneLabels(
          'MTH2–3: 56 kPa; heel_lateral: 17 kPa; toes2_4.',
        ),
        'Ball of foot (middle): 56 kPa; Heel (outer side): 17 kPa; Middle toes (2–4).',
      );
    },
  );

  test('eight-zone order matches the firmware channel contract', () {
    expect(
      SensorZone.values,
      orderedEquals(<SensorZone>[
        SensorZone.heelMedial,
        SensorZone.heelLateral,
        SensorZone.midfootLateral,
        SensorZone.mth1,
        SensorZone.mth2_3,
        SensorZone.mth5,
        SensorZone.bigToe,
        SensorZone.toes2_4,
      ]),
    );
    expect(
      SensorZone.values.map((zone) => zone.label),
      orderedEquals(<String>[
        'Heel (inner side)',
        'Heel (outer side)',
        'Outer middle of foot',
        'Ball of foot (big-toe side)',
        'Ball of foot (middle)',
        'Ball of foot (outer side)',
        'Big toe',
        'Middle toes (2–4)',
      ]),
    );
  });

  test('plainLabel exists and is non-empty for all 8 zones', () {
    for (final zone in SensorZone.values) {
      expect(zone.plainLabel, isNotEmpty);
    }
    expect(
      SensorZone.values.map((zone) => zone.plainLabel),
      orderedEquals(<String>[
        'Heel (inner side)',
        'Heel (outer side)',
        'Outer middle of foot',
        'Ball of foot (big-toe side)',
        'Ball of foot (middle)',
        'Ball of foot (outer side)',
        'Big toe',
        'Middle toes (2–4)',
      ]),
    );
  });
}
