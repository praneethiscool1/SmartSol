import '../models/personal_baseline.dart';
import '../models/walking_session.dart';

/// Builds a local, within-person reference from valid sessions of one modality.
/// A simulated reference remains demonstration-only and is never a health norm.
class PersonalBaselineService {
  const PersonalBaselineService();

  PersonalBaseline build(
    Iterable<WalkingSession> sessions, {
    required bool isSimulated,
  }) {
    final eligible = sessions
        .where((session) => session.isSimulated == isSimulated)
        .where(
          (session) =>
              session.metrics.gaitAnalysis.isSuitableForPatternComparison,
        )
        .toList(growable: false);
    final values = <String, List<double>>{
      'Mean load index': eligible
          .map((session) => session.metrics.meanLoad)
          .toList(),
      'Rearfoot load index': eligible
          .map(
            (session) => session.metrics.regionalLoadIndices['Rearfoot'] ?? 0,
          )
          .toList(),
      'Forefoot load index': eligible
          .map(
            (session) => session.metrics.regionalLoadIndices['Forefoot'] ?? 0,
          )
          .toList(),
      'Cadence estimate': eligible
          .map((session) => session.metrics.gaitAnalysis.estimatedCadenceSpm)
          .whereType<double>()
          .toList(),
    };
    return PersonalBaseline(
      sessionCount: eligible.length,
      requiredSessionCount: PersonalBaseline.minimumSessions,
      isSimulatedReference: isSimulated,
      metrics: values.map(
        (name, samples) => MapEntry(name, _metric(name, samples)),
      ),
    );
  }

  BaselineComparison? compareMeanLoad(
    WalkingSession session,
    Iterable<WalkingSession> priorSessions,
  ) {
    final baseline = build(priorSessions, isSimulated: session.isSimulated);
    if (!baseline.isEstablished) return null;
    final metric = baseline.metrics['Mean load index'];
    if (metric == null || metric.sessionCount == 0) return null;
    final value = session.metrics.meanLoad;
    final difference = metric.mean == 0
        ? null
        : (value - metric.mean) / metric.mean * 100;
    final zScore = metric.standardDeviation == 0
        ? null
        : (value - metric.mean) / metric.standardDeviation;
    return BaselineComparison(
      baseline: baseline,
      metricName: metric.name,
      value: value,
      percentDifference: difference,
      standardDeviationsFromBaseline: zScore,
    );
  }

  BaselineMetric _metric(String name, List<double> samples) {
    if (samples.isEmpty) {
      return BaselineMetric(
        name: name,
        mean: 0,
        standardDeviation: 0,
        sessionCount: 0,
      );
    }
    final mean = samples.reduce((left, right) => left + right) / samples.length;
    final variance =
        samples
            .map((sample) => (sample - mean) * (sample - mean))
            .reduce((left, right) => left + right) /
        samples.length;
    return BaselineMetric(
      name: name,
      mean: mean,
      standardDeviation: variance.sqrt(),
      sessionCount: samples.length,
    );
  }
}

extension on double {
  double sqrt() {
    var estimate = this == 0 ? 0.0 : this;
    for (var index = 0; index < 12 && estimate != 0; index++) {
      estimate = (estimate + this / estimate) / 2;
    }
    return estimate;
  }
}
