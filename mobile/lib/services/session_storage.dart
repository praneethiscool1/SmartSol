import '../models/walking_session.dart';

/// Persistence boundary that keeps database details out of UI and controller code.
abstract class SessionStorage {
  Future<void> initialize();
  Future<WalkingSession> save(WalkingSession session);
  Future<List<WalkingSession>> fetchSummaries();
  Future<WalkingSession?> load(int id);
  Future<void> delete(int id);
  Future<void> close();
}
