import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/app.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

void main() {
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
    expect(
      find.text('Precision gait & plantar load monitoring'),
      findsOneWidget,
    );
  });
}
