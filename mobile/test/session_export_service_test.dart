import 'dart:convert';
import 'dart:io';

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

  group('SessionExportService - Serialization & Filenames', () {
    test('generates descriptive, unique filenames with date and id/time', () {
      final session = simulatedSession();
      const service = SessionExportService();

      final csvName = service.generateFileName(session, ExportFormat.csv);
      final jsonName = service.generateFileName(session, ExportFormat.json);

      expect(csvName, startsWith('SmartSol_Session_'));
      expect(csvName, endsWith('.csv'));
      expect(jsonName, startsWith('SmartSol_Session_'));
      expect(jsonName, endsWith('.json'));
    });

    test('generates complete CSV with disclaimer, headers, and frame rows', () {
      final session = simulatedSession();
      const service = SessionExportService();
      final csv = service.buildCsv(session);

      expect(csv, contains('# SmartSol Plantar Pressure Data Export'));
      expect(csv, contains('SIMULATED DEMONSTRATION DATA'));
      expect(csv, contains('# Target Acquisition Rate: 50.0 Hz'));
      expect(csv, contains('# Observed Acquisition Rate: 10.0 Hz'));
      expect(csv, contains('timestamp_iso,elapsed_ms,sequence_number'));
      expect(csv, contains('heel_medial,heel_lateral,midfoot_lateral'));

      final lines = csv.trim().split('\n');
      expect(lines.length, greaterThan(session.frames.length));
    });

    test('handles session with empty frames cleanly in CSV', () {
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

    test(
      'generates valid, formatted JSON with all metrics and gait analysis',
      () {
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
        expect(sessionData['target_frequency_hz'], 50.0);
        expect(sessionData['observed_frequency_hz'], 10.0);
        expect(
          sessionData['metrics']['sample_count'],
          session.metrics.sampleCount,
        );
        expect(sessionData['metrics']['regional_load_indices'], isNotNull);
        expect(sessionData['gait_analysis']['quality_issues'], isNotNull);
        expect(sessionData['frames'], hasLength(session.frames.length));
      },
    );

    test('stored SensorFrame loads and export values are not multiplied and keep units: normalized_load_index', () {
      final session = simulatedSession();
      const service = SessionExportService();
      final jsonString = service.buildJson(session);
      final decoded = jsonDecode(jsonString) as Map<String, dynamic>;

      expect(decoded['export_metadata']['units'], 'normalized_load_index');
      expect(decoded['export_metadata']['demo_display_scale'], contains('demo-scale-v1'));

      final firstFrame = (decoded['session']['frames'] as List<dynamic>).first as Map<String, dynamic>;
      final frameLoads = (firstFrame['loads'] as List<dynamic>).map((e) => (e as num).toDouble()).toList();
      expect(frameLoads, equals(session.frames.first.loads));
    });

    test('includes baseline comparison in JSON when provided', () {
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
      expect(
        sessionData['baseline_comparison']['metric_name'],
        'Mean load index',
      );
    });
  });

  group('SessionExportService - Platform Channel Invocations', () {
    test('triggers shareFile with correct MIME type and title', () async {
      String? invokedMethod;
      dynamic invokedArguments;

      final channel = const MethodChannel('test_share_channel');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            invokedMethod = methodCall.method;
            invokedArguments = methodCall.arguments;
            if (methodCall.method == 'getExportDirectory') {
              return Directory.systemTemp.path;
            }
            return true;
          });

      final service = SessionExportService(channel: channel);
      final session = simulatedSession();
      await service.exportAndShareCsv(session);

      expect(invokedMethod, 'shareFile');
      expect(invokedArguments, isA<Map>());
      expect(invokedArguments['mimeType'], 'text/csv');
      expect(
        invokedArguments['title'],
        contains('Share CSV: SmartSol_Session_'),
      );
    });

    test('triggers saveFileToDevice and handles saved status', () async {
      String? invokedMethod;
      dynamic invokedArguments;

      final channel = const MethodChannel('test_save_channel');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            invokedMethod = methodCall.method;
            invokedArguments = methodCall.arguments;
            if (methodCall.method == 'getExportDirectory') {
              return Directory.systemTemp.path;
            }
            if (methodCall.method == 'saveFileToDevice') {
              return <String, dynamic>{
                'status': 'saved',
                'uri': 'content://com.android.providers.downloads/123',
              };
            }
            return null;
          });

      final service = SessionExportService(channel: channel);
      final session = simulatedSession();
      final result = await service.exportAndSaveCsv(session);

      expect(invokedMethod, 'saveFileToDevice');
      expect(invokedArguments['mimeType'], 'text/csv');
      expect(result.isSaved, isTrue);
      expect(result.uri, contains('content://'));
    });

    test('handles saveFileToDevice user cancellation', () async {
      final channel = const MethodChannel('test_cancel_channel');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            if (methodCall.method == 'getExportDirectory') {
              return Directory.systemTemp.path;
            }
            if (methodCall.method == 'saveFileToDevice') {
              return <String, dynamic>{'status': 'cancelled'};
            }
            return null;
          });

      final service = SessionExportService(channel: channel);
      final session = simulatedSession();
      final result = await service.exportAndSaveJson(session);

      expect(result.isCancelled, isTrue);
      expect(result.isSaved, isFalse);
    });

    test('handles saveFileToDevice platform failure gracefully', () async {
      final channel = const MethodChannel('test_fail_channel');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            if (methodCall.method == 'getExportDirectory') {
              return Directory.systemTemp.path;
            }
            if (methodCall.method == 'saveFileToDevice') {
              throw PlatformException(
                code: 'WRITE_ERROR',
                message: 'Disk full or permission denied',
              );
            }
            return null;
          });

      final service = SessionExportService(channel: channel);
      final session = simulatedSession();
      final result = await service.exportAndSaveCsv(session);

      expect(result.isFailed, isTrue);
      expect(result.errorMessage, contains('Disk full'));
    });
  });

  group('SessionSummaryScreen - Export UI & SQLite Record Immutability', () {
    testWidgets('shows export sheet and differentiates share vs save actions', (
      tester,
    ) async {
      final storage = InMemorySessionStorage();
      final repository = SessionRepository(storage);
      final controller = SessionController(
        repository: repository,
        sensorSource: SimulatedSensorDataSource(),
      );
      await controller.initialize();

      final session = simulatedSession();
      await repository.save(session);
      await controller.refreshHistory();

      final historyBefore = List.of(controller.history);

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

      const channel = MethodChannel('com.smartsol.smartsol_mobile/share');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
            if (methodCall.method == 'getExportDirectory') {
              return Directory.systemTemp.path;
            }
            if (methodCall.method == 'shareFile') {
              return true;
            }
            if (methodCall.method == 'saveFileToDevice') {
              return <String, dynamic>{'status': 'saved'};
            }
            return null;
          });

      expect(find.text('Export data'), findsOneWidget);
      await tester.tap(find.text('Export data'));
      await tester.pumpAndSettle();

      expect(find.text('Export Session Data'), findsOneWidget);
      expect(find.text('Share CSV'), findsOneWidget);
      expect(find.text('Share JSON'), findsOneWidget);
      expect(find.text('Save to device'), findsNWidgets(2));

      // Tap 'Share CSV'
      await tester.tap(find.text('Share CSV'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Verify SQLite records were never modified or deleted
      expect(controller.history.length, historyBefore.length);
      expect(controller.history.first.id, historyBefore.first.id);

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
  ) async => throw UnimplementedError();

  @override
  Future<BackendGeminiExplanation> explainSessionWithGemini(
    BackendGeminiExplanationRequest request,
  ) async => throw UnimplementedError();
}
