/// Presentation helpers for the user-facing AI report.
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
  'statistical_deviation' => 'Comparison with your previous sessions',
  'data_limitation' => 'Data quality and limitations',
  _ => 'Report detail',
};
