import 'package:flutter/widgets.dart';

import 'app.dart';
import 'controllers/session_controller.dart';
import 'repositories/session_repository.dart';
import 'services/demo_sensor_data_source.dart';
import 'services/sqlite_session_storage.dart';
import 'services/recording_draft_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SmartSolApp(
      controller: SessionController(
        repository: SessionRepository(SqliteSessionStorage()),
        sensorSource: DemoSensorDataSource(),
        draftStore: SqliteRecordingDraftStore(),
      ),
    ),
  );
}
