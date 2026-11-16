import '../models/sensor_frame.dart';
import '../models/walking_session.dart';
import 'session_storage.dart';

/// Test storage with the same behavioral contract as the SQLite implementation.
class InMemorySessionStorage implements SessionStorage {
  final Map<int, WalkingSession> _sessions = <int, WalkingSession>{};
  int _nextId = 1;

  @override
  Future<void> initialize() async {}

  @override
  Future<WalkingSession> save(WalkingSession session) async {
    final id = session.id ?? _nextId++;
    final withDiagnostics = session.diagnostics == null
        ? WalkingSession(
            id: session.id,
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            activeDuration: session.activeDuration,
            isSimulated: session.isSimulated,
            frames: session.frames,
            metrics: session.metrics,
            context: session.context,
            diagnostics: session.effectiveDiagnostics,
          )
        : session;
    final saved = withDiagnostics.withId(id);
    _sessions[id] = saved;
    return saved;
  }

  @override
  Future<List<WalkingSession>> fetchSummaries() async {
    final values = _sessions.values
        .map(
          (session) => WalkingSession(
            id: session.id,
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            activeDuration: session.activeDuration,
            isSimulated: session.isSimulated,
            frames: const <SensorFrame>[],
            metrics: session.metrics,
            context: session.context,
            diagnostics: session.diagnostics,
          ),
        )
        .toList();
    values.sort((left, right) => right.startedAt.compareTo(left.startedAt));
    return values;
  }

  @override
  Future<WalkingSession?> load(int id) async => _sessions[id];

  @override
  Future<void> delete(int id) async {
    _sessions.remove(id);
  }

  @override
  Future<void> close() async {}
}
