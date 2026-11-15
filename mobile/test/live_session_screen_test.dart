import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/sensor_zone.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/live_session_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/sensor_data_source.dart';
import 'package:smartsol_mobile/widgets/foot_pressure_map.dart';

void main() {
  testWidgets(
    'renders correctly on a compact viewport without overflow and controls pinned',
    (tester) async {
      // Set compact screen size (e.g., 360 x 520)
      tester.view.physicalSize = const Size(360, 520);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final source = _MockSensorDataSource();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: source,
      );
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          home: LiveSessionScreen(
            controller: controller,
            backend: _MockBackendGateway(),
          ),
        ),
      );
      await tester.pump();

      // Verify no overflow errors were triggered
      expect(tester.takeException(), isNull);

      // Verify FootPressureMap is rendered
      expect(find.byType(FootPressureMap), findsOneWidget);
      expect(find.text('Live plantar load map'), findsOneWidget);

      // Verify bottom controls are visible and pinned in bottomNavigationBar
      expect(find.text('Start simulated session'), findsOneWidget);

      // Start session
      await tester.tap(find.text('Start simulated session'));
      await tester.pump();

      // Now in recording phase, controls show 'Pause' and 'Stop & save'
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Stop & save'), findsOneWidget);

      // Emit a frame to verify sensor readings update
      source.emit(
        SensorFrame(
          timestamp: DateTime.now(),
          sequence: 1,
          loads: List<double>.filled(SensorZone.values.length, 45.0),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);

      // Pause session
      await tester.tap(find.text('Pause'));
      await tester.pump();
      expect(find.text('Resume'), findsOneWidget);

      controller.dispose();
    },
  );
}

class _MockSensorDataSource implements SensorDataSource {
  final StreamController<SensorFrame> _controller =
      StreamController<SensorFrame>.broadcast(sync: true);
  SensorStreamStatus _status = SensorStreamStatus.idle;

  @override
  Stream<SensorFrame> get frames => _controller.stream;

  @override
  SensorStreamStatus get status => _status;

  @override
  bool get isSimulated => true;

  void emit(SensorFrame frame) => _controller.add(frame);

  @override
  Future<void> start() async {
    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> pause() async {
    _status = SensorStreamStatus.paused;
  }

  @override
  Future<void> resume() async {
    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> stop() async {
    _status = SensorStreamStatus.idle;
  }

  @override
  Future<void> dispose() => _controller.close();
}

class _MockBackendGateway implements BackendGateway {
  @override
  Future<BackendHealth> checkHealth() async => const BackendHealth(
        status: 'ok',
        service: 'smartsol-backend',
        mode: 'offline',
      );

  @override
  Future<BackendModelStatus> fetchModelStatus() async =>
      const BackendModelStatus(
        modelVersion: 'not-trained',
        trainedModelAvailable: false,
        clinicalValidationAvailable: false,
        supportedTasks: <String>[],
        limitation: 'No trained model.',
      );

  @override
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  ) async =>
      throw UnimplementedError();

  @override
  Future<BackendGeminiStatus> fetchGeminiStatus() async =>
      const BackendGeminiStatus(
        configured: false,
        model: 'gemini-3.6-flash',
        simulatedDataOnly: true,
        detail: 'Not configured',
      );

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async =>
      throw UnimplementedError();
}
