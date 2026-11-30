import 'dart:math' as math;

import '../models/personal_baseline.dart';
import '../models/walking_session.dart';
import 'demo_sensor_data_source.dart';

/// Builds a local, within-person reference from valid sessions of one modality.
/// A simulated reference remains demonstration-only and is never a health norm.
class PersonalBaselineService {
  const PersonalBaselineService();

  static String _scenario(WalkingSession session) =>
      session.context['scenario'] ?? 'steady';

  static String _task(WalkingSession session) =>
      session.context['task'] ?? 'Walking demo';

  DemoScenario? walkingDemoFor(WalkingSession session) {
    if (!session.isSimulated || _task(session) != 'Walking demo') return null;
    for (final demo in DemoScenario.walkingChoices) {
      if (demo.name == _scenario(session)) return demo;
    }
    return null;
  }

  Map<DemoScenario, PersonalBaseline> walkingDemoProgress(
    Iterable<WalkingSession> history,
  ) => {
    for (final demo in DemoScenario.walkingChoices)
      demo: build(
        history.where(
          (session) =>
              _scenario(session) == demo.name &&
              _task(session) == 'Walking demo',
        ),
        isSimulated: true,
      ),
  };

  static bool contextsMatch(WalkingSession a, WalkingSession b) {
    // Footwear and surface were optional labels and never affected the simulator.
    if (a.isSimulated && b.isSimulated) {
      return _scenario(a) == _scenario(b) && _task(a) == _task(b);
    }
    return a.isSimulated == b.isSimulated &&
        [
          'scenario',
          'task',
          'footwear',
          'surface',
        ].every((key) => a.context[key] == b.context[key]);
  }

  /// Progress counts all matching saved sessions, including the viewed session
  /// if it qualifies. Historical comparisons separately exclude that session.
  PersonalBaseline progressFor(
    WalkingSession session,
    Iterable<WalkingSession> history,
  ) => build(
    history.where((candidate) => contextsMatch(session, candidate)),
    isSimulated: session.isSimulated,
  );

  /// Only completed, non-overlapping recordings preceding the selected session.
  Iterable<WalkingSession> priorSessionsFor(
    WalkingSession session,
    Iterable<WalkingSession> history,
  ) => history.where(
    (candidate) =>
        !identical(candidate, session) &&
        contextsMatch(session, candidate) &&
        (session.id == null || candidate.id != session.id) &&
        candidate.startedAt.isBefore(session.startedAt) &&
        !candidate.endedAt.isAfter(session.startedAt),
  );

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
      'Midfoot load index': eligible
          .map((session) => session.metrics.regionalLoadIndices['Midfoot'] ?? 0)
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
    return compareMetric(session, 'Mean load index', priorSessions);
  }

  BaselineComparison? compareMetric(
    WalkingSession session,
    String metricName,
    Iterable<WalkingSession> priorSessions,
  ) {
    final baseline = build(
      priorSessionsFor(session, priorSessions),
      isSimulated: session.isSimulated,
    );
    return compareValueWithBaseline(
      _extractMetricValue(session, metricName),
      metricName,
      baseline,
    );
  }

  BaselineComparison? compareValueWithBaseline(
    double? value,
    String metricName,
    PersonalBaseline baseline,
  ) {
    if (value == null || !baseline.isEstablished) return null;
    final metric = baseline.metrics[metricName];
    if (metric == null || metric.sessionCount < baseline.requiredSessionCount) {
      return null;
    }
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

  double? _extractMetricValue(WalkingSession session, String metricName) {
    return switch (metricName) {
      'Mean load index' => session.metrics.meanLoad,
      'Rearfoot load index' => session.metrics.regionalLoadIndices['Rearfoot'],
      'Midfoot load index' => session.metrics.regionalLoadIndices['Midfoot'],
      'Forefoot load index' => session.metrics.regionalLoadIndices['Forefoot'],
      'Cadence estimate' => session.metrics.gaitAnalysis.estimatedCadenceSpm,
      _ => null,
    };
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
      standardDeviation: math.sqrt(math.max(0.0, variance)),
      sessionCount: samples.length,
    );
  }
}
