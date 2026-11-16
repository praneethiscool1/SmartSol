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
  String get label => switch (this) {
    SensorZone.heelMedial => 'Heel medial',
    SensorZone.heelLateral => 'Heel lateral',
    SensorZone.midfootLateral => 'Lateral midfoot',
    SensorZone.mth1 => 'MTH1',
    SensorZone.mth2_3 => 'MTH2–3',
    SensorZone.mth5 => 'MTH5',
    SensorZone.bigToe => 'Big toe',
    SensorZone.toes2_4 => 'Toes 2–4',
  };

  /// Everyday wording for patient-facing screens. Use [label] (anatomical)
  /// only in technical details.
  String get plainLabel => switch (this) {
    SensorZone.heelMedial => 'Heel (inner side)',
    SensorZone.heelLateral => 'Heel (outer side)',
    SensorZone.midfootLateral => 'Outer middle of foot',
    SensorZone.mth1 => 'Ball of foot (big-toe side)',
    SensorZone.mth2_3 => 'Ball of foot (middle)',
    SensorZone.mth5 => 'Ball of foot (outer side)',
    SensorZone.bigToe => 'Big toe',
    SensorZone.toes2_4 => 'Other toes',
  };

  String get shortLabel => switch (this) {
    SensorZone.heelMedial => 'Heel M',
    SensorZone.heelLateral => 'Heel L',
    SensorZone.midfootLateral => 'Mid L',
    SensorZone.mth1 => 'MTH1',
    SensorZone.mth2_3 => 'MTH2–3',
    SensorZone.mth5 => 'MTH5',
    SensorZone.bigToe => 'Toe 1',
    SensorZone.toes2_4 => 'Toes 2–4',
  };
}
