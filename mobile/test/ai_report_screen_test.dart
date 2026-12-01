import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartsol_mobile/services/backend_client.dart';
import 'package:smartsol_mobile/services/backend_config.dart';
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

  testWidgets('a successful Gemini report displays without backend analysis', (
    tester,
  ) async {
    final response = Completer<BackendGeminiExplanation>();
    final gateway = _GeminiReadyGateway(explanation: response.future);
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
      250,
    );
    await tester.tap(find.byType(Checkbox).first);
    await tester.scrollUntilVisible(
      find.text('Allow a Gemini cloud explanation for this demo'),
      250,
    );
    await tester.tap(find.byType(Checkbox).last);
    await tester.scrollUntilVisible(
      find.text('Generate Gemini explanation'),
      250,
    );
    await tester.tap(find.text('Generate Gemini explanation'));
    await tester.pump();
    expect(find.text('Generating Gemini explanation…'), findsOneWidget);

    response.complete(
      const BackendGeminiExplanation(
        model: 'gemini-3.6-flash',
        reportTitle: 'Simulated walk explanation',
        sessionSummary: 'A summary of eight simulated zones.',
        keyObservations: ['The example is simulated.'],
        baselineExplanation: 'There is no comparison in this demo.',
        metricExplanations: ['Values are demo estimates.'],
        dataQualityExplanation: 'Simulated input.',
        safeNextSteps: ['Review the demo summary.'],
        professionalAssessmentGuidance:
            'Ask a qualified professional about persistent symptoms.',
        limitations: ['Educational demonstration.'],
        isDemo: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Generating Gemini explanation…'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Gemini-generated explanation'),
      160,
    );
    expect(find.text('Gemini-generated explanation'), findsOneWidget);
    expect(find.text('Simulated walk explanation'), findsOneWidget);
    expect(gateway.geminiCalls, 1);
    expect(gateway.analysisCalls, 0);
    controller.dispose();
  });

  testWidgets(
    'a stalled Gemini request shows the error without a duplicate report',
    (tester) async {
      final response = Completer<BackendGeminiExplanation>();
      final gateway = _GeminiReadyGateway(explanation: response.future);
      final controller = _controller();
      addTearDown(controller.dispose);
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
        250,
      );
      await tester.tap(find.byType(Checkbox).first);
      await tester.scrollUntilVisible(
        find.text('Allow a Gemini cloud explanation for this demo'),
        250,
      );
      await tester.tap(find.byType(Checkbox).last);
      final generate = find.text('Generate Gemini explanation');
      await tester.scrollUntilVisible(generate, 250);
      await tester.tap(generate);
      await tester.pump();
      expect(
        find.textContaining('Generating Gemini explanation'),
        findsOneWidget,
      );
      expect(find.text('On-device walking report'), findsNothing);

      response.completeError(
        const BackendResponseException('Deadline exceeded', statusCode: 504),
      );
      await tester.pumpAndSettle();
      expect(find.text('On-device walking report'), findsNothing);
      expect(find.textContaining('Gemini took too long'), findsOneWidget);
      expect(find.text('Gemini-generated explanation'), findsNothing);
      expect(gateway.geminiCalls, 1);
    },
  );

  testWidgets('a Gemini gateway error keeps the local report available', (
    tester,
  ) async {
    final controller = _controller();
    await tester.pumpWidget(
      MaterialApp(
        home: AiReportScreen(
          controller: controller,
          session: simulatedSession(),
          backend: _GeminiReadyGateway(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Send this summary for local backend analysis'),
      250,
    );
    await tester.tap(find.byType(Checkbox).first);
    await tester.scrollUntilVisible(
      find.text('Allow a Gemini cloud explanation for this demo'),
      250,
    );
    await tester.tap(find.byType(Checkbox).last);
    await tester.scrollUntilVisible(
      find.text('Generate Gemini explanation'),
      250,
    );
    await tester.tap(find.text('Generate Gemini explanation'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Gemini could not provide an explanation'),
      findsOneWidget,
    );
    expect(
      find.textContaining('could not produce a valid explanation'),
      findsNothing,
    );
    await tester.scrollUntilVisible(find.text('What we noticed'), 250);
    expect(find.text('What we noticed'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('hosted reports require two separate consent choices', (
    tester,
  ) async {
    final controller = _controller();
    var posts = 0;
    final backend = BackendClient(
      config: const BackendConfig(
        hosted: true,
        baseUrl: 'https://staging.example.test',
      ),
      accessToken: () async => 'test-token',
      httpClient: MockClient((request) async {
        if (request.method == 'POST') {
          posts++;
          return http.Response('{"detail":"Synthetic response"}', 503);
        }
        final body = switch (request.url.path) {
          '/health' =>
            '{"status":"ok","service":"smartsol-backend","mode":"offline"}',
          '/api/v1/ai/status' => '{"configured":true,"model":"test","simulated_data_only":true,"detail":"Synthetic"}',
          _ => '{"model_version":"none","trained_model_available":false,"clinical_validation_available":false,"supported_tasks":[],"limitation":"Synthetic"}',
        };
        return http.Response(body, 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AiReportScreen(
          controller: controller,
          session: simulatedSession(),
          backend: backend,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Request backend analysis'), 200);
    await tester.tap(find.text('Request backend analysis'));
    await tester.pumpAndSettle();
    expect(posts, 0);
    final consent = find.text('Send this summary to SmartSol cloud');
    await tester.scrollUntilVisible(consent, -160);
    await tester.tap(consent);
    await tester.scrollUntilVisible(
      find.text('Generate Gemini explanation'),
      200,
    );
    await tester.tap(find.text('Generate Gemini explanation'));
    await tester.pumpAndSettle();
    expect(posts, 0);
    expect(find.textContaining('Separate consent is required'), findsOneWidget);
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
    throw const BackendResponseException('Unavailable', statusCode: 502);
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
  _GeminiReadyGateway({this.explanation});

  final Future<BackendGeminiExplanation>? explanation;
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
    if (explanation case final pending?) return pending;
    throw const BackendResponseException('Unavailable', statusCode: 502);
  }
}
