import '../models/sensor_zone.dart';

/// Presentation helpers for the user-facing walking report.
///
/// These helpers deliberately do not change backend values. They only make
/// supported report fields understandable and avoid repeated limitations.
List<String> uniqueReportMessages(Iterable<String> messages) {
  final seen = <String>{};
  return messages
      .where((message) => seen.add(message.trim().toLowerCase()))
      .toList(growable: false);
}

String reportStatusLabel(String status) => switch (status) {
  'demonstration_only' => 'Demonstration only',
  'insufficient_data' => 'Not enough usable data',
  'pattern_observation' => 'Pattern observation',
  _ => status.replaceAll('_', ' '),
};

String reportObservationTitle(String kind) => switch (kind) {
  'measured_observation' => 'What we observed',
  'statistical_deviation' => 'Compared with your earlier sessions',
  'data_limitation' => 'Things to know',
  _ => 'Report detail',
};

/// Translates sensor codes that older cloud responses can still contain.
String useWalkingReportZoneLabels(String text) => text.replaceAllMapped(
  _zoneCode,
  (match) =>
      _reportZoneCodes[match[0]!.toLowerCase().replaceAll(
            RegExp(r'[\s_\u2013\u2014-]+'),
            '',
          )]!
          .label,
);

final _zoneCode = RegExp(
  r'\b(?:heel_medial|heel_lateral|midfoot_lateral|lateral midfoot|heel medial|heel lateral|mth\s*2[\s_\u2013\u2014-]*3|mth\s*[15]|big_toe|toes_?2_4)\b',
  caseSensitive: false,
);
const _reportZoneCodes = {
  'heelmedial': SensorZone.heelMedial,
  'heellateral': SensorZone.heelLateral,
  'midfootlateral': SensorZone.midfootLateral,
  'lateralmidfoot': SensorZone.midfootLateral,
  'mth1': SensorZone.mth1,
  'mth23': SensorZone.mth2_3,
  'mth5': SensorZone.mth5,
  'bigtoe': SensorZone.bigToe,
  'toes24': SensorZone.toes2_4,
};
