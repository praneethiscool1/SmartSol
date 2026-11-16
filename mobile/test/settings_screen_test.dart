import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/controllers/theme_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/settings_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/preferences_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';

import 'support/session_fixture.dart';

void main() {
  testWidgets('SettingsScreen displays sensor, backend, and storage metrics', (
    tester,
  ) async {
    final storage = InMemoryPreferencesStorage();
    final themeCtrl = ThemeController(storage: storage);
    await themeCtrl.initialize();

    final sessionRepo = SessionRepository(InMemorySessionStorage());
    final sessionCtrl = SessionController(
      repository: sessionRepo,
      sensorSource: SimulatedSensorDataSource(),
    );
    await sessionCtrl.initialize();

    // Save a dummy session to test storage metrics
    final testSession = simulatedSession();
    await sessionRepo.save(testSession);
    await sessionCtrl.refreshHistory();

    final gateway = _MockGateway();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SettingsScreen(
          themeController: themeCtrl,
          sessionController: sessionCtrl,
          backend: gateway,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Check Appearance
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);

    // Check Sensor Configuration
    expect(find.text('Sensor & Hardware Configuration'), findsOneWidget);
    expect(find.text('Active input: Simulated insole'), findsOneWidget);
    expect(find.textContaining('50 Hz target'), findsOneWidget);
    expect(find.text('ESP32-S3 BLE Hardware'), findsOneWidget);
    expect(
      find.text('Hardware not connected (Pending Phase 7)'),
      findsOneWidget,
    );

    // Check Backend & AI
    expect(find.text('Backend & AI Services'), findsOneWidget);
    expect(find.text('FastAPI backend connected'), findsOneWidget);
    expect(find.text('Configured (gemini-3.6-flash)'), findsOneWidget);

    // Check Storage
    await tester.scrollUntilVisible(
      find.text('Storage & Data Management'),
      200,
    );
    expect(find.text('Storage & Data Management'), findsOneWidget);
    expect(find.text('Sessions'), findsOneWidget);

    // Check Demo and technical tools
    final readinessTile = find.text('Readiness and demo lab');
    await tester.scrollUntilVisible(readinessTile, 300);
    expect(find.text('Demo and technical tools'), findsOneWidget);
    expect(readinessTile, findsOneWidget);

    final clearBtn = find.text('Clear all session data');
    await tester.scrollUntilVisible(clearBtn, 300);
    await tester.ensureVisible(clearBtn);
    await tester.pumpAndSettle();

    // Test clear storage dialog
    await tester.tap(clearBtn);
    await tester.pumpAndSettle();

    expect(find.text('Clear all session data?'), findsOneWidget);
    expect(find.text('Delete all'), findsOneWidget);

    await tester.tap(find.text('Delete all'));
    await tester.pumpAndSettle();

    expect(sessionCtrl.history, isEmpty);
    sessionCtrl.dispose();
  });
}

class _MockGateway implements BackendGateway {
  @override
  Future<BackendHealth> checkHealth() async => const BackendHealth(
    status: 'ok',
    service: 'smartsol-backend',
    mode: 'development',
  );

  @override
  Future<BackendGeminiStatus> fetchGeminiStatus() async =>
      const BackendGeminiStatus(
        configured: true,
        model: 'gemini-3.6-flash',
        simulatedDataOnly: true,
        detail: 'Simulated mode',
      );

  @override
  Future<BackendModelStatus> fetchModelStatus() async =>
      const BackendModelStatus(
        modelVersion: 'none',
        trainedModelAvailable: false,
        clinicalValidationAvailable: false,
        supportedTasks: <String>[],
        limitation: 'None',
      );

  @override
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  ) async => throw UnimplementedError();

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async => throw UnimplementedError();
}
