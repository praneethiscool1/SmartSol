import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/home_screen.dart';
import 'package:smartsol_mobile/screens/live_session_screen.dart';
import 'package:smartsol_mobile/screens/session_summary_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';

import 'support/session_fixture.dart';

class _NoopBackendGateway implements BackendGateway {
  @override
  Future<BackendHealth> checkHealth() async => throw UnimplementedError();

  @override
  Future<BackendGeminiStatus> fetchGeminiStatus() async =>
      throw UnimplementedError();

  @override
  Future<BackendModelStatus> fetchModelStatus() async =>
      throw UnimplementedError();

  @override
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  ) async => throw UnimplementedError();

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const viewports = <Size>[Size(360, 640), Size(320, 568)];

  for (final size in viewports) {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final themeName = theme.brightness == Brightness.light ? 'Light' : 'Dark';
      final prefix =
          '${size.width.toInt()}x${size.height.toInt()} ($themeName)';

      testWidgets('HomeScreen (empty) renders without overflow on $prefix', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = SessionController(
          repository: SessionRepository(InMemorySessionStorage()),
          sensorSource: SimulatedSensorDataSource(),
        );
        await controller.initialize();

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: HomeScreen(
                controller: controller,
                onOpenSession: (_) async {},
                onOpenLiveSession: () async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'HomeScreen (with session) renders without overflow on $prefix',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final storage = InMemorySessionStorage();
          final session = simulatedSession(frameCount: 50);
          await storage.save(session);
          final repo = SessionRepository(storage);
          final controller = SessionController(
            repository: repo,
            sensorSource: SimulatedSensorDataSource(),
          );
          await controller.initialize();

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: HomeScreen(
                  controller: controller,
                  onOpenSession: (_) async {},
                  onOpenLiveSession: () async {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );

      testWidgets('LiveSessionScreen renders without overflow on $prefix', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final controller = SessionController(
          repository: SessionRepository(InMemorySessionStorage()),
          sensorSource: SimulatedSensorDataSource(),
        );
        await controller.initialize();

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: LiveSessionScreen(
              controller: controller,
              backend: _NoopBackendGateway(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });

      testWidgets('SessionSummaryScreen renders without overflow on $prefix', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = InMemorySessionStorage();
        final session = simulatedSession(frameCount: 50);
        await storage.save(session);
        final repo = SessionRepository(storage);
        final controller = SessionController(
          repository: repo,
          sensorSource: SimulatedSensorDataSource(),
        );
        await controller.initialize();

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: SessionSummaryScreen(
              controller: controller,
              session: session,
              backend: _NoopBackendGateway(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });
    }
  }
}
