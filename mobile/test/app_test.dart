import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/app.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

import 'support/session_fixture.dart';

void main() {
  testWidgets(
    'home shows separate saved progress even when the latest demo changes',
    (tester) async {
      final storage = InMemorySessionStorage();
      await storage.save(simulatedSession(daysAgo: 2).withId(2));
      await storage.save(simulatedSession(daysAgo: 1).withId(3));
      await storage.save(
        simulatedSession(context: const {'scenario': 'slower'}),
      );
      final controller = SessionController(
        repository: SessionRepository(storage),
        sensorSource: SimulatedSensorDataSource(),
      );
      await controller.initialize();
      await tester.pumpWidget(SmartSolApp(controller: controller));
      await tester.scrollUntilVisible(
        find.text('Personal baseline by demo'),
        250,
      );
      expect(find.text('Steady walking'), findsOneWidget);
      expect(find.text('2/5'), findsOneWidget);
      expect(find.text('Slow walking'), findsOneWidget);
      expect(find.text('1/5'), findsOneWidget);
    },
  );

  testWidgets('home keeps simulated data visibly labelled', (tester) async {
    final controller = SessionController(
      repository: SessionRepository(InMemorySessionStorage()),
      sensorSource: SimulatedSensorDataSource(),
    );
    await tester.pumpWidget(SmartSolApp(controller: controller));
    await tester.pump();

    expect(
      find.text('Demo — simulated pressure, not real sensor measurements'),
      findsOneWidget,
    );
    expect(find.text('Simulator connected'), findsOneWidget);
    expect(find.text('Explore eight zones of foot load'), findsOneWidget);
  });
}
