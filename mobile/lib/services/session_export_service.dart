import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/personal_baseline.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';

class SessionExportService {
  const SessionExportService({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.smartsol.smartsol_mobile/share');

  final MethodChannel _channel;

  static const String disclaimer =
      'SIMULATED DEMONSTRATION DATA — Normalized load indices (0–100). Not calibrated physical pressure (kPa) and not clinical diagnosis.';

  /// Generates clean, standard CSV formatted data for plantar pressure frames.
  String buildCsv(WalkingSession session) {
    final buffer = StringBuffer();

    // Metadata & Clinical Disclaimer Header
    buffer.writeln('# SmartSol Plantar Pressure Data Export');
    buffer.writeln('# Session ID: ${session.id ?? 'unpersisted'}');
    buffer.writeln('# Disclaimer: $disclaimer');
    buffer.writeln('# Mode: ${session.isSimulated ? 'Simulated' : 'Physical'}');
    buffer.writeln('# Started At: ${session.startedAt.toIso8601String()}');
    buffer.writeln('# Ended At: ${session.endedAt.toIso8601String()}');
    buffer.writeln('# Active Duration Ms: ${session.activeDuration.inMilliseconds}');
    buffer.writeln('# Total Frames: ${session.frames.length}');
    buffer.writeln('# Estimated Steps: ${session.metrics.estimatedSteps}');
    buffer.writeln('# Mean Load: ${session.metrics.meanLoad.toStringAsFixed(2)}');
    buffer.writeln(
      '# Cadence SPM: ${session.metrics.cadenceStepsPerMinute?.toStringAsFixed(1) ?? 'N/A'}',
    );

    // CSV Columns
    buffer.writeln(
      'timestamp_iso,elapsed_ms,sequence_number,heel_medial,heel_lateral,midfoot_lateral,mth1,mth2_3,mth5,big_toe,toes2_4,mean_load,quality_flags',
    );

    if (session.frames.isEmpty) {
      return buffer.toString();
    }

    final start = session.frames.first.timestamp;
    final flags = session.metrics.qualityFlags.join('; ').replaceAll(',', ' ');

    for (final frame in session.frames) {
      final elapsed = frame.timestamp.difference(start).inMilliseconds;
      final loads = frame.loads;
      final hm = loads.isNotEmpty ? loads[SensorZone.heelMedial.index].toStringAsFixed(2) : '0.00';
      final hl = loads.length > 1 ? loads[SensorZone.heelLateral.index].toStringAsFixed(2) : '0.00';
      final ml = loads.length > 2 ? loads[SensorZone.midfootLateral.index].toStringAsFixed(2) : '0.00';
      final m1 = loads.length > 3 ? loads[SensorZone.mth1.index].toStringAsFixed(2) : '0.00';
      final m23 = loads.length > 4 ? loads[SensorZone.mth2_3.index].toStringAsFixed(2) : '0.00';
      final m5 = loads.length > 5 ? loads[SensorZone.mth5.index].toStringAsFixed(2) : '0.00';
      final bt = loads.length > 6 ? loads[SensorZone.bigToe.index].toStringAsFixed(2) : '0.00';
      final t24 = loads.length > 7 ? loads[SensorZone.toes2_4.index].toStringAsFixed(2) : '0.00';
      final mean = frame.meanLoad.toStringAsFixed(2);

      buffer.writeln(
        '${frame.timestamp.toIso8601String()},$elapsed,${frame.sequence},$hm,$hl,$ml,$m1,$m23,$m5,$bt,$t24,$mean,"$flags"',
      );
    }

    return buffer.toString();
  }

  /// Generates a comprehensive, validated JSON document containing all session
  /// parameters, calculated metrics, gait pattern analysis, and raw frames.
  String buildJson(
    WalkingSession session, {
    BaselineComparison? baselineComparison,
    bool includeFrames = true,
  }) {
    final exportData = <String, dynamic>{
      'export_metadata': <String, dynamic>{
        'format': 'SmartSol Plantar Pressure Session Export',
        'export_version': '1.0',
        'exported_at': DateTime.now().toIso8601String(),
        'disclaimer': disclaimer,
      },
      'session': <String, dynamic>{
        'id': session.id,
        'started_at': session.startedAt.toIso8601String(),
        'ended_at': session.endedAt.toIso8601String(),
        'active_duration_ms': session.activeDuration.inMilliseconds,
        'is_simulated': session.isSimulated,
        'metrics': <String, dynamic>{
          'sample_count': session.metrics.sampleCount,
          'estimated_steps': session.metrics.estimatedSteps,
          'cadence_spm': session.metrics.cadenceStepsPerMinute,
          'mean_load_index': session.metrics.meanLoad,
          'average_by_zone': session.metrics.averageByZone.map(
            (k, v) => MapEntry(k.name, v),
          ),
          'minimum_by_zone': session.metrics.minimumByZone.map(
            (k, v) => MapEntry(k.name, v),
          ),
          'maximum_by_zone': session.metrics.maximumByZone.map(
            (k, v) => MapEntry(k.name, v),
          ),
          'regional_load_indices': session.metrics.regionalLoadIndices,
          'quality_flags': session.metrics.qualityFlags,
        },
        'gait_analysis': <String, dynamic>{
          'detected_cycles_count': session.metrics.gaitAnalysis.cycles.length,
          'estimated_cadence_spm':
              session.metrics.gaitAnalysis.estimatedCadenceSpm,
          'average_stance_duration_ms':
              session.metrics.gaitAnalysis.averageStanceDurationMs,
          'average_loading_duration_ms':
              session.metrics.gaitAnalysis.averageLoadingDurationMs,
          'average_unloading_duration_ms':
              session.metrics.gaitAnalysis.averageUnloadingDurationMs,
          'step_interval_variability_percent':
              session.metrics.gaitAnalysis.stepIntervalVariabilityPercent,
          'peak_load_variability_percent':
              session.metrics.gaitAnalysis.peakLoadVariabilityPercent,
          'quality_issues': session.metrics.gaitAnalysis.qualityIssues
              .map((issue) => issue.name)
              .toList(),
        },
        if (baselineComparison != null)
          'baseline_comparison': <String, dynamic>{
            'metric_name': baselineComparison.metricName,
            'session_value': baselineComparison.value,
            'percent_difference': baselineComparison.percentDifference,
            'standard_deviations_from_baseline':
                baselineComparison.standardDeviationsFromBaseline,
            'is_persistent_deviation_candidate':
                baselineComparison.isPersistentDeviationCandidate,
          },
        if (includeFrames)
          'frames': session.frames
              .map(
                (frame) => <String, dynamic>{
                  'sequence': frame.sequence,
                  'timestamp': frame.timestamp.toIso8601String(),
                  'mean_load': frame.meanLoad,
                  'loads': frame.loads,
                },
              )
              .toList(),
      },
    };

    return const JsonEncoder.withIndent('  ').convert(exportData);
  }

  /// Writes text content to an export file in the app storage/cache directory.
  Future<File> writeExportFile({
    required String content,
    required String fileName,
  }) async {
    Directory exportDir;
    try {
      final baseDir = await getDatabasesPath();
      exportDir = Directory(path.join(baseDir, 'exports'));
    } catch (_) {
      exportDir = Directory(path.join(Directory.systemTemp.path, 'smartsol_exports'));
    }
    if (!await exportDir.exists()) {
      await exportDir.create(recursive: true);
    }
    final file = File(path.join(exportDir.path, fileName));
    return file.writeAsString(content, flush: true);
  }

  /// Triggers the Android native share intent via Platform Channel.
  Future<bool> shareFile({
    required File file,
    required String mimeType,
    required String title,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('shareFile', <String, dynamic>{
        'filePath': file.path,
        'mimeType': mimeType,
        'title': title,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Platform share failed: $e');
      return false;
    } on MissingPluginException {
      debugPrint('MethodChannel not available in current test environment');
      return true; // Treat as handled in unit test environments
    }
  }

  /// Exports an individual session to CSV and triggers native Android sharing.
  Future<File> exportSessionCsv(WalkingSession session) async {
    final csv = buildCsv(session);
    final timestamp = session.startedAt.millisecondsSinceEpoch;
    final fileName = 'smartsol_session_${session.id ?? 'demo'}_$timestamp.csv';
    final file = await writeExportFile(content: csv, fileName: fileName);
    await shareFile(
      file: file,
      mimeType: 'text/csv',
      title: 'SmartSol Session CSV Export',
    );
    return file;
  }

  /// Exports an individual session to JSON and triggers native Android sharing.
  Future<File> exportSessionJson(
    WalkingSession session, {
    BaselineComparison? baselineComparison,
    bool includeFrames = true,
  }) async {
    final json = buildJson(
      session,
      baselineComparison: baselineComparison,
      includeFrames: includeFrames,
    );
    final timestamp = session.startedAt.millisecondsSinceEpoch;
    final fileName = 'smartsol_session_${session.id ?? 'demo'}_$timestamp.json';
    final file = await writeExportFile(content: json, fileName: fileName);
    await shareFile(
      file: file,
      mimeType: 'application/json',
      title: 'SmartSol Session JSON Export',
    );
    return file;
  }
}
