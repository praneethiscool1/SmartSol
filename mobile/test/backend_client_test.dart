import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smartsol_mobile/services/backend_client.dart';
import 'package:smartsol_mobile/services/backend_config.dart';
import 'package:smartsol_mobile/services/session_backend_mapper.dart';

import 'support/session_fixture.dart';

void main() {
  BackendClient clientFor(
    Future<http.Response> Function(http.Request) handler,
  ) => BackendClient(
    httpClient: MockClient(handler),
    config: const BackendConfig(baseUrl: 'http://127.0.0.1:8000'),
  );

  test('checks backend health and model status', () async {
    final client = clientFor((request) async {
      if (request.url.path == '/health') {
        return http.Response(
          jsonEncode(<String, Object>{
            'status': 'ok',
            'service': 'smartsol-backend',
            'mode': 'offline',
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode(<String, Object>{
          'model_version': 'not-trained',
          'trained_model_available': false,
          'clinical_validation_available': false,
          'supported_tasks': <String>['dataset validation'],
          'limitation': 'No trained model.',
        }),
        200,
      );
    });

    final health = await client.checkHealth();
    final model = await client.fetchModelStatus();

    expect(health.status, 'ok');
    expect(model.trainedModelAvailable, isFalse);
  });

  test('maps and submits only summary data for a simulated session', () async {
    final session = simulatedSession();
    final request = const SessionBackendMapper().map(session);
    final client = clientFor((httpRequest) async {
      expect(httpRequest.url.path, '/api/v1/analyze-session');
      final body = jsonDecode(httpRequest.body) as Map<String, dynamic>;
      expect(body['data_source'], 'simulated');
      expect(body['zone_summaries'], hasLength(8));
      expect(body.containsKey('frames'), isFalse);
      return http.Response(_analysisJson(), 200);
    });

    final response = await client.analyzeSession(request);

    expect(response.assessmentStatus, 'demonstration_only');
    expect(response.dataSource, 'simulated');
  });

  test('rejects invalid backend JSON', () async {
    final client = clientFor((request) async => http.Response('{}', 200));

    expect(client.checkHealth(), throwsA(isA<BackendResponseException>()));
  });

  test('surfaces a backend disconnection', () async {
    final client = clientFor(
      (request) async => throw http.ClientException('offline'),
    );

    expect(client.checkHealth(), throwsA(isA<BackendConnectionException>()));
  });
}

String _analysisJson() => jsonEncode(<String, Object>{
  'schema_version': 'smartsol.analysis-response.v1',
  'provenance': 'backend_rule_engine_v1',
  'data_source': 'simulated',
  'assessment_status': 'demonstration_only',
  'model_status': 'no_trained_model',
  'uncertainty': 'Demo only.',
  'observations': <Map<String, String>>[
    <String, String>{'kind': 'measured_observation', 'message': 'Eight zones.'},
  ],
  'limitations': <String>['Simulated data'],
  'safe_next_steps': <String>['Keep it educational.'],
});
