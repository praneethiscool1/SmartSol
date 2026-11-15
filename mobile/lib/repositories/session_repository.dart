import '../models/walking_session.dart';
import '../services/session_storage.dart';

class SessionRepository {
  const SessionRepository(this._storage);

  final SessionStorage _storage;

  Future<void> initialize() => _storage.initialize();
  Future<WalkingSession> save(WalkingSession session) => _storage.save(session);
  Future<List<WalkingSession>> fetchSummaries() => _storage.fetchSummaries();
  Future<WalkingSession?> load(int id) => _storage.load(id);
  Future<void> delete(int id) => _storage.delete(id);
  Future<void> close() => _storage.close();
}
