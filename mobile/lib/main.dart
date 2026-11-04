import 'package:flutter/widgets.dart';

import 'app.dart';
import 'controllers/session_controller.dart';
import 'repositories/session_repository.dart';
import 'services/simulated_sensor_data_source.dart';
import 'services/sqlite_session_storage.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SmartSolApp(
      controller: SessionController(
        repository: SessionRepository(SqliteSessionStorage()),
        sensorSource: SimulatedSensorDataSource(),
      ),
    ),
  );
}
