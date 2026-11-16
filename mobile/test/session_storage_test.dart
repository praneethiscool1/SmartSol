import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
  test(
    'in-memory storage saves summaries, complete frames, and deletions',
    () async {
      final storage = InMemorySessionStorage();
      await storage.initialize();
      final source = SimulatedSensorDataSource();
      final startedAt = DateTime(2026, 10, 16, 10);
      final frames = List<SensorFrame>.generate(3, (index) {
        final sample = source.frameAt(
          Duration(milliseconds: index * 100),
          sequence: index,
        );
        return SensorFrame(
          timestamp: startedAt.add(Duration(milliseconds: index * 100)),
          sequence: index,
          loads: sample.loads,
        );
      });
      final session = WalkingSession(
        id: null,
        startedAt: startedAt,
        endedAt: startedAt.add(const Duration(milliseconds: 300)),
        activeDuration: const Duration(milliseconds: 300),
        isSimulated: true,
        frames: frames,
        metrics: const AnalyticsService().calculate(
          frames: frames,
          activeDuration: const Duration(milliseconds: 300),
        ),
      );

      final saved = await storage.save(session);
      final summaries = await storage.fetchSummaries();
      final loaded = await storage.load(saved.id!);

      expect(saved.id, isNotNull);
      expect(summaries, hasLength(1));
      expect(summaries.single.frames, isEmpty);
      expect(loaded?.frames, hasLength(3));

      await storage.delete(saved.id!);
      expect(await storage.fetchSummaries(), isEmpty);
    },
  );

  test(
    'storage preserves diagnostics across save, summaries, and load',
    () async {
      final storage = InMemorySessionStorage();
      await storage.initialize();
      final startedAt = DateTime(2026, 11, 4, 21, 0, 0);
      final frames = List<SensorFrame>.generate(5, (index) {
        return SensorFrame(
          timestamp: startedAt.add(Duration(milliseconds: index * 20)),
          sequence: index,
          loads: const [10, 10, 10, 10, 10, 10, 10, 10],
        );
      });

      final session = WalkingSession(
        id: null,
        startedAt: startedAt,
        endedAt: startedAt.add(const Duration(milliseconds: 100)),
        activeDuration: const Duration(milliseconds: 100),
        isSimulated: true,
        frames: frames,
        metrics: const AnalyticsService().calculate(
          frames: frames,
          activeDuration: const Duration(milliseconds: 100),
        ),
      );

      final saved = await storage.save(session);
      expect(saved.diagnostics, isNotNull);
      expect(saved.diagnostics!.targetFrequencyHz, 50.0);
      expect(saved.diagnostics!.callbacksExecuted, 5);

      final summaries = await storage.fetchSummaries();
      expect(summaries.single.diagnostics, isNotNull);
      expect(summaries.single.diagnostics!.callbacksExecuted, 5);

      final loaded = await storage.load(saved.id!);
      expect(loaded?.diagnostics, isNotNull);
      expect(loaded!.diagnostics!.callbacksExecuted, 5);
      expect(loaded.diagnostics!.intervalStats?.meanIntervalMs, 20.0);

      await storage.close();
    },
  );

  test('repository delegates close to underlying storage', () async {
    final storage = InMemorySessionStorage();
    final repo = SessionRepository(storage);
    await repo.initialize();
    await repo.close();
  });
}
