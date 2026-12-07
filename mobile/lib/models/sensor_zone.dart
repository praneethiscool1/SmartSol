/// The single source of truth for SmartSol's eight physical sensing regions.
///
/// The order matches firmware `kChannelLabels` and the KiCad P1...P8 mapping.
enum SensorZone {
  heelMedial,
  heelLateral,
  midfootLateral,
  mth1,
  mth2_3,
  mth5,
  bigToe,
  toes2_4,
}

extension SensorZoneDetails on SensorZone {
  String get plainLabel => label;

  String get label => switch (this) {
    SensorZone.heelMedial => 'Heel (inner side)',
    SensorZone.heelLateral => 'Heel (outer side)',
    SensorZone.midfootLateral => 'Outer middle of foot',
    SensorZone.mth1 => 'Ball of foot (big-toe side)',
    SensorZone.mth2_3 => 'Ball of foot (middle)',
    SensorZone.mth5 => 'Ball of foot (outer side)',
    SensorZone.bigToe => 'Big toe',
    SensorZone.toes2_4 => 'Middle toes (2–4)',
  };

  String get shortLabel => switch (this) {
    SensorZone.heelMedial => 'Inner heel',
    SensorZone.heelLateral => 'Outer heel',
    SensorZone.midfootLateral => 'Outer midfoot',
    SensorZone.mth1 => 'Inner ball',
    SensorZone.mth2_3 => 'Middle ball',
    SensorZone.mth5 => 'Outer ball',
    SensorZone.bigToe => 'Big toe',
    SensorZone.toes2_4 => 'Middle toes',
  };
}
