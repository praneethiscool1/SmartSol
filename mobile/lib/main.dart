import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'controllers/session_controller.dart';
import 'repositories/session_repository.dart';
import 'services/demo_sensor_data_source.dart';
import 'services/backend_client.dart';
import 'services/backend_config.dart';
import 'services/hosted_account.dart';
import 'services/sqlite_session_storage.dart';
import 'services/recording_draft_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const config = BackendConfig();
  HostedAccount? account;
  if (config.hosted) {
    const projectUrl = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    final project = Uri.tryParse(projectUrl);
    if (project != null &&
        project.scheme == 'https' &&
        project.host.endsWith('.supabase.co') &&
        project.userInfo.isEmpty &&
        !project.hasQuery &&
        !project.hasFragment &&
        (project.path.isEmpty || project.path == '/') &&
        key.startsWith('sb_publishable_')) {
      try {
        await Supabase.initialize(
          url: projectUrl,
          publishableKey: key,
          debug: false,
          authOptions: FlutterAuthClientOptions(
            detectSessionInUri: false,
            localStorage: SecureSessionStorage(project.host),
          ),
        );
        account = HostedAccount(Supabase.instance.client.auth);
      } catch (_) {
        // Local recording and reports remain available if secure storage fails.
      }
    }
  }
  runApp(
    SmartSolApp(
      backend: BackendClient(config: config, account: account),
      controller: SessionController(
        repository: SessionRepository(SqliteSessionStorage()),
        sensorSource: DemoSensorDataSource(),
        draftStore: SqliteRecordingDraftStore(),
      ),
    ),
  );
}
