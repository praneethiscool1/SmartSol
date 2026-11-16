/// A local reference distribution derived from repeated valid sessions.
///
/// It represents a user's own prior measurements, not a population norm or a
/// diagnosis threshold.
class BaselineMetric {
  const BaselineMetric({
    required this.name,
    required this.mean,
    required this.standardDeviation,
    required this.sessionCount,
  });

  final String name;
  final double mean;
  final double standardDeviation;
  final int sessionCount;
}

class PersonalBaseline {
  const PersonalBaseline({
    required this.sessionCount,
    required this.requiredSessionCount,
    required this.isSimulatedReference,
    required this.metrics,
  });

  static const int minimumSessions = 5;

  final int sessionCount;
  final int requiredSessionCount;
  final bool isSimulatedReference;
  final Map<String, BaselineMetric> metrics;

  bool get isEstablished => sessionCount >= requiredSessionCount;
}

class BaselineComparison {
  const BaselineComparison({
    required this.baseline,
    required this.metricName,
    required this.value,
    required this.percentDifference,
    required this.standardDeviationsFromBaseline,
  });

  final PersonalBaseline baseline;
  final String metricName;
  final double value;
  final double? percentDifference;
  final double? standardDeviationsFromBaseline;

  bool get isUnusualComparedWithBaseline =>
      baseline.isEstablished &&
      standardDeviationsFromBaseline != null &&
      standardDeviationsFromBaseline!.abs() >= 2;

  /// Retained for the v1 contract. Persistence requires longitudinal evidence.
  bool get isPersistentDeviationCandidate => false;
}
