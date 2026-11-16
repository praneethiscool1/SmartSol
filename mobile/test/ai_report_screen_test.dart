import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/ai_report_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/utils/report_presentation.dart';

import 'support/session_fixture.dart';

void main() {
  testWidgets('declining consent keeps the report offline', (tester) async {
    final gateway = _FakeGateway();
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: AiReportScreen(
          controller: controller,
          session: simulatedSession(),
          backend: gateway,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Demo — simulated pressure'), findsOneWidget);
    expect(find.text('Your walking summary'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Request backend analysis'), 300);
    await tester.tap(find.text('Request backend analysis'));
    await tester.pump();

    expect(find.textContaining('Consent is required'), findsOneWidget);
    expect(gateway.analysisCalls, 0);
    expect(find.text('What we noticed'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Technical details'), 500);
    expect(find.text('Technical details'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('backend disconnection preserves the local fallback', (
    tester,
  ) async {
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: AiReportScreen(
          controller: controller,
          session: simulatedSession(),
          backend: _OfflineGateway(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.scrollUntilVisible(find.text('What we noticed'), 300);
    expect(find.text('What we noticed'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('declining Gemini consent does not request a cloud explanation', (
    tester,
  ) async {
    final gateway = _GeminiReadyGateway();
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: AiReportScreen(
          controller: controller,
          session: simulatedSession(),
          backend: gateway,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Send this summary for local backend analysis'),
      300,
    );
    await tester.tap(find.byType(Checkbox).first);
    await tester.scrollUntilVisible(
      find.text('Generate Gemini explanation'),
      300,
    );
    await tester.tap(find.text('Generate Gemini explanation'));
    await tester.pump();

    expect(find.textContaining('Separate consent is required'), findsOneWidget);
    expect(gateway.geminiCalls, 0);
    controller.dispose();
  });

  test('deduplicates backend limitations and uses plain-language labels', () {
    expect(
      uniqueReportMessages(<String>[
        'Simulated data limitation',
        'simulated data limitation',
        'No calibrated pressure units',
      ]),
      <String>['Simulated data limitation', 'No calibrated pressure units'],
    );
    expect(reportObservationTitle('measured_observation'), 'What we observed');
    expect(
      reportObservationTitle('statistical_deviation'),
      'Compared with your earlier sessions',
    );
  });
}

SessionController _controller() => SessionController(
  repository: SessionRepository(InMemorySessionStorage()),
  sensorSource: SimulatedSensorDataSource(),
);

class _FakeGateway implements BackendGateway {
  var analysisCalls = 0;

  @override
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  ) async {
    analysisCalls++;
    throw UnimplementedError();
  }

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
  Future<BackendGeminiStatus> fetchGeminiStatus() async =>
      const BackendGeminiStatus(
        configured: false,
        model: 'gemini-3.6-flash',
        simulatedDataOnly: true,
        detail: 'Gemini is not configured.',
      );

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async => throw UnimplementedError();
}

class _OfflineGateway extends _FakeGateway {
  @override
  Future<BackendHealth> checkHealth() async =>
      throw const BackendConnectionException('offline');

  @override
  Future<BackendModelStatus> fetchModelStatus() async =>
      throw const BackendConnectionException('offline');
}

class _GeminiReadyGateway extends _FakeGateway {
  var geminiCalls = 0;

  @override
  Future<BackendGeminiStatus> fetchGeminiStatus() async =>
      const BackendGeminiStatus(
        configured: true,
        model: 'gemini-3.6-flash',
        simulatedDataOnly: true,
        detail: 'Configured for simulated data.',
      );

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async {
    geminiCalls++;
    throw UnimplementedError();
  }
}
