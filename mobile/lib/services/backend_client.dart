import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/backend_models.dart';
import 'backend_config.dart';
import 'backend_gateway.dart';
import 'hosted_account.dart';

class BackendConnectionException implements Exception {
  const BackendConnectionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackendResponseException implements Exception {
  const BackendResponseException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class BackendClient implements BackendGateway {
  BackendClient({
    http.Client? httpClient,
    BackendConfig? config,
    this.account,
    Future<String?> Function()? accessToken,
  }) : _httpClient = httpClient ?? http.Client(),
       _config = config ?? const BackendConfig(),
       _accessToken = accessToken ?? account?.accessToken;

  final http.Client _httpClient;
  final BackendConfig _config;
  final HostedAccount? account;
  final Future<String?> Function()? _accessToken;

  bool get isHosted => _config.hosted;
  String get _backendLabel =>
      isHosted ? 'SmartSol cloud backend' : 'SmartSol development backend';

  Uri _endpoint(String path) {
    final uri = _config.endpoint(path);
    if (isHosted &&
        (uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty ||
            uri.hasQuery ||
            uri.hasFragment)) {
      throw const BackendConnectionException(
        'The SmartSol cloud address must use HTTPS.',
      );
    }
    return uri;
  }

  @override
  Future<BackendHealth> checkHealth() async {
    final body = await _get('/health');
    return BackendHealth(
      status: _string(body, 'status'),
      service: _string(body, 'service'),
      mode: _string(body, 'mode'),
    );
  }

  @override
  Future<BackendModelStatus> fetchModelStatus() async {
    final body = await _get('/api/v1/models/status');
    return BackendModelStatus(
      modelVersion: _string(body, 'model_version'),
      trainedModelAvailable: _bool(body, 'trained_model_available'),
      clinicalValidationAvailable: _bool(body, 'clinical_validation_available'),
      supportedTasks: _stringList(body, 'supported_tasks'),
      limitation: _string(body, 'limitation'),
    );
  }

  @override
  Future<BackendAnalysisResponse> analyzeSession(
    BackendSessionAnalysisRequest request,
  ) async {
    final body = await _post('/api/v1/analyze-session', request.toJson());
    const permittedStatuses = <String>{
      'demonstration_only',
      'insufficient_data',
      'pattern_observation',
    };
    final status = _string(body, 'assessment_status');
    if (!permittedStatuses.contains(status)) {
      throw const BackendResponseException(
        'Backend returned an unknown analysis status.',
      );
    }
    final observationsRaw = _list(body, 'observations');
    final observations = observationsRaw
        .map((item) {
          if (item is! Map<String, dynamic>) {
            throw const BackendResponseException(
              'Backend observations have an invalid format.',
            );
          }
          return BackendObservation(
            kind: _string(item, 'kind'),
            message: _string(item, 'message'),
          );
        })
        .toList(growable: false);
    final response = BackendAnalysisResponse(
      schemaVersion: _string(body, 'schema_version'),
      provenance: _string(body, 'provenance'),
      dataSource: _string(body, 'data_source'),
      assessmentStatus: status,
      modelStatus: _string(body, 'model_status'),
      uncertainty: _string(body, 'uncertainty'),
      observations: observations,
      limitations: _stringList(body, 'limitations'),
      safeNextSteps: _stringList(body, 'safe_next_steps'),
    );
    if (response.schemaVersion != 'smartsol.analysis-response.v1' ||
        response.provenance != 'backend_rule_engine_v1') {
      throw const BackendResponseException(
        'Backend response provenance is not supported.',
      );
    }
    return response;
  }

  @override
  Future<BackendGeminiStatus> fetchGeminiStatus() async {
    final body = await _get('/api/v1/ai/status');
    return BackendGeminiStatus(
      configured: _bool(body, 'configured'),
      model: _string(body, 'model'),
      simulatedDataOnly: _bool(body, 'simulated_data_only'),
      detail: _string(body, 'detail'),
    );
  }

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async {
    final body = await _post(
      '/api/v1/ai/explain-session',
      request.toJson(),
      timeout: _config.aiTimeout,
    );
    if (_string(body, 'schema_version') != 'smartsol.gemini-explanation.v1' ||
        _string(body, 'provider') != 'google_gemini' ||
        _string(body, 'generation_status') != 'generated') {
      throw const BackendResponseException(
        'Backend returned an unsupported Gemini explanation.',
      );
    }
    return BackendGeminiExplanation(
      model: _string(body, 'model'),
      reportTitle: _string(body, 'report_title'),
      sessionSummary: _string(body, 'session_summary'),
      keyObservations: _stringList(body, 'key_observations'),
      baselineExplanation: _string(body, 'baseline_explanation'),
      metricExplanations: _stringList(body, 'metric_explanations'),
      dataQualityExplanation: _string(body, 'data_quality_explanation'),
      safeNextSteps: _stringList(body, 'safe_next_steps'),
      professionalAssessmentGuidance: _string(
        body,
        'professional_assessment_guidance',
      ),
      limitations: _stringList(body, 'limitations'),
      isDemo: _bool(body, 'is_demo'),
    );
  }

  Future<Map<String, dynamic>> _get(String path, {Duration? timeout}) async {
    final effectiveTimeout = timeout ?? _config.timeout;
    late http.Response response;
    try {
      response = await _httpClient
          .get(_endpoint(path))
          .timeout(effectiveTimeout);
    } on http.ClientException catch (_) {
      throw BackendConnectionException('Cannot reach the $_backendLabel.');
    } on TimeoutException catch (_) {
      throw BackendConnectionException(
        'The request to the $_backendLabel timed out (${effectiveTimeout.inSeconds}s).',
      );
    }
    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> payload, {
    Duration? timeout,
  }) async {
    final effectiveTimeout = timeout ?? _config.timeout;
    late http.Response response;
    try {
      final uri = _endpoint(path);
      final encoded = jsonEncode(payload);
      if (isHosted) {
        String? token;
        try {
          token = await _accessToken?.call().timeout(_config.timeout);
        } catch (_) {
          throw const BackendResponseException(
            'Could not refresh your cloud session. Check your connection or sign in again.',
            statusCode: 401,
          );
        }
        if (token == null || token.isEmpty) {
          throw const BackendResponseException(
            'Sign in to request a SmartSol cloud report.',
            statusCode: 401,
          );
        }
        final request = http.Request('POST', uri)
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Content-Type'] = 'application/json'
          ..body = encoded;
        response = await _httpClient
            .send(request)
            .then(http.Response.fromStream)
            .timeout(effectiveTimeout);
      } else {
        response = await _httpClient
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: encoded,
            )
            .timeout(effectiveTimeout);
      }
    } on http.ClientException catch (_) {
      throw BackendConnectionException('Cannot reach the $_backendLabel.');
    } on TimeoutException catch (_) {
      throw BackendConnectionException(
        'The request to the $_backendLabel timed out (${effectiveTimeout.inSeconds}s).',
      );
    }
    return _decodeResponse(response);
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'Backend request failed (${response.statusCode}).';
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['detail'] is String) {
          message = decoded['detail'] as String;
        }
      } on FormatException {
        // Retain the safe status-only message for non-JSON proxy responses.
      }
      throw BackendResponseException(message, statusCode: response.statusCode);
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const BackendResponseException('Backend returned invalid JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackendResponseException('Backend returned invalid JSON.');
    }
    return decoded;
  }

  String _string(Map<String, dynamic> body, String key) {
    final value = body[key];
    if (value is! String || value.isEmpty) {
      throw BackendResponseException('Backend response is missing "$key".');
    }
    return value;
  }

  bool _bool(Map<String, dynamic> body, String key) {
    final value = body[key];
    if (value is! bool) {
      throw BackendResponseException('Backend response has an invalid "$key".');
    }
    return value;
  }

  List<dynamic> _list(Map<String, dynamic> body, String key) {
    final value = body[key];
    if (value is! List<dynamic>) {
      throw BackendResponseException('Backend response has an invalid "$key".');
    }
    return value;
  }

  List<String> _stringList(Map<String, dynamic> body, String key) =>
      _list(body, key)
          .map((item) {
            if (item is! String) {
              throw BackendResponseException(
                'Backend response has an invalid "$key".',
              );
            }
            return item;
          })
          .toList(growable: false);
}
