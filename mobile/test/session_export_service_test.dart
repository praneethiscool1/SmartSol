import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/backend_models.dart';
import 'package:smartsol_mobile/models/personal_baseline.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/session_summary_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/session_export_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';

import 'support/session_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SessionExportService - CSV Generation', () {
    test('generates complete CSV with disclaimer, headers, and frame rows', () {
      final session = simulatedSession();
      const service = SessionExportService();
      final csv = service.buildCsv(session);

      expect(csv, contains('# SmartSol Plantar Pressure Data Export'));
      expect(csv, contains('SIMULATED DEMONSTRATION DATA'));
      expect(csv, contains('timestamp_iso,elapsed_ms,sequence_number'));
      expect(csv, contains('heel_medial,heel_lateral,midfoot_lateral'));

      final lines = csv.trim().split('\n');
      // At least metadata lines + column header + frame rows
      expect(lines.length, greaterThan(session.frames.length));
    });

    test('handles session with empty frames cleanly', () {
      final emptySession = WalkingSession(
        id: 99,
        startedAt: DateTime.now(),
        endedAt: DateTime.now(),
        activeDuration: Duration.zero,
        isSimulated: true,
        frames: const <SensorFrame>[],
        metrics: simulatedSession().metrics,
      );
      const service = SessionExportService();
      final csv = service.buildCsv(emptySession);

      expect(csv, contains('timestamp_iso,elapsed_ms,sequence_number'));
      expect(csv, contains('# Total Frames: 0'));
    });
  });

  group('SessionExportService - JSON Generation', () {
    test('generates valid, formatted JSON with all metrics and gait analysis', () {
      final session = simulatedSession();
      const service = SessionExportService();
      final jsonString = service.buildJson(session);

      final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
      expect(decoded.containsKey('export_metadata'), isTrue);
      expect(decoded['export_metadata']['format'], contains('SmartSol'));
      expect(
        decoded['export_metadata']['disclaimer'],
        contains('SIMULATED DEMONSTRATION DATA'),
      );

      final sessionData = decoded['session'] as Map<String, dynamic>;
      expect(sessionData['is_simulated'], isTrue);
      expect(sessionData['metrics']['sample_count'], session.metrics.sampleCount);
      expect(sessionData['metrics']['regional_load_indices'], isNotNull);
      expect(sessionData['gait_analysis']['quality_issues'], isNotNull);
      expect(sessionData['frames'], hasLength(session.frames.length));
    });

    test('includes baseline comparison when provided', () {
      final session = simulatedSession();
      const service = SessionExportService();
      const comparison = BaselineComparison(
        baseline: PersonalBaseline(
          sessionCount: 5,
          requiredSessionCount: 5,
          isSimulatedReference: true,
          metrics: <String, BaselineMetric>{},
        ),
        metricName: 'Mean load index',
        value: 45.0,
        percentDifference: 12.5,
        standardDeviationsFromBaseline: 1.2,
      );

      final jsonString = service.buildJson(
        session,
        baselineComparison: comparison,
      );
      final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
      final sessionData = decoded['session'] as Map<String, dynamic>;

      expect(sessionData.containsKey('baseline_comparison'), isTrue);
      expect(sessionData['baseline_comparison']['percent_difference'], 12.5);
    });
  });

  group('SessionExportService - Platform Channel Invocation', () {
    test('triggers shareFile on platform channel', () async {
      String? invokedMethod;
      dynamic invokedArguments;

      final channel = const MethodChannel('test_share_channel');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
        invokedMethod = methodCall.method;
        invokedArguments = methodCall.arguments;
        return true;
      });

      final service = SessionExportService(channel: channel);
      final session = simulatedSession();
      await service.exportSessionCsv(session);

      expect(invokedMethod, 'shareFile');
      expect(invokedArguments, isA<Map>());
      expect(invokedArguments['mimeType'], 'text/csv');
      expect(invokedArguments['title'], 'SmartSol Session CSV Export');
    });
  });

  group('SessionSummaryScreen - Export UI', () {
    testWidgets('shows export bottom sheet and options', (tester) async {
      final session = simulatedSession();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: SimulatedSensorDataSource(),
      );
      await controller.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: SessionSummaryScreen(
            controller: controller,
            session: session,
            backend: _NoopGateway(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Export data'), findsOneWidget);
      await tester.tap(find.text('Export data'));
      await tester.pumpAndSettle();

      expect(find.text('Export Session Data'), findsOneWidget);
      expect(find.text('CSV Export (Raw frames & loads)'), findsOneWidget);
      expect(find.text('JSON Export (Full report & analysis)'), findsOneWidget);

      controller.dispose();
    });
  });
}

class _NoopGateway implements BackendGateway {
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
  ) async =>
      throw UnimplementedError();

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async =>
      throw UnimplementedError();
}
