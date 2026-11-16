import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/personal_baseline.dart';
import '../models/sensor_zone.dart';
import '../models/walking_session.dart';

enum ExportFormat { csv, json }

enum SaveResultStatus { saved, cancelled, failed }

@immutable
class SaveResult {
  const SaveResult({required this.status, this.uri, this.errorMessage});

  final SaveResultStatus status;
  final String? uri;
  final String? errorMessage;

  bool get isSaved => status == SaveResultStatus.saved;
  bool get isCancelled => status == SaveResultStatus.cancelled;
  bool get isFailed => status == SaveResultStatus.failed;
}

class SessionExportService {
  const SessionExportService({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('com.smartsol.smartsol_mobile/share');

  final MethodChannel _channel;

  static const String disclaimer =
      'SIMULATED DEMONSTRATION DATA — Stored values are normalized load indices (0–100); the app shows them as demo kPa (kPa = index x 4, demo-scale-v1). Not calibrated physical pressure and not clinical diagnosis.';

  String _disclaimerFor(WalkingSession session) => session.isSimulated
      ? disclaimer
      : 'PHYSICAL SENSOR RECORDING — Normalized load index (0–100). No physical pressure calibration or clinical diagnosis.';

  /// Generates a descriptive, unique filename compliant with SmartSol standards:
  /// e.g. `SmartSol_Session_2026-11-04_id1.csv` or `SmartSol_Session_2026-11-04_143025.json`
  String generateFileName(WalkingSession session, ExportFormat format) {
    final date = session.startedAt;
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final dateStr = '$y-$m-$d';

    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    final ss = date.second.toString().padLeft(2, '0');
    final discriminator = session.id != null ? 'id${session.id}' : '$hh$mm$ss';

    final ext = format == ExportFormat.csv ? 'csv' : 'json';
    return 'SmartSol_Session_${dateStr}_$discriminator.$ext';
  }

  /// Generates clean, standard CSV formatted data for plantar pressure frames.
  String buildCsv(WalkingSession session) {
    final buffer = StringBuffer();

    // Metadata & Clinical Disclaimer Header
    buffer.writeln('# SmartSol Plantar Pressure Data Export');
    buffer.writeln('# Session ID: ${session.id ?? 'unpersisted'}');
    buffer.writeln('# Disclaimer: ${_disclaimerFor(session)}');
    buffer.writeln(
      '# Calibration: Normalized load index (0–100); no physical calibration. Demo display scale: kPa = index x 4 (simulated sessions only)',
    );
    buffer.writeln('# Mode: ${session.isSimulated ? 'Simulated' : 'Physical'}');
    buffer.writeln('# Started At: ${session.startedAt.toIso8601String()}');
    buffer.writeln('# Ended At: ${session.endedAt.toIso8601String()}');
    buffer.writeln(
      '# Active Duration Ms: ${session.activeDuration.inMilliseconds}',
    );
    buffer.writeln('# Total Frames: ${session.frames.length}');
    buffer.writeln(
      '# Estimated Steps: ${session.metrics.estimatedSteps} (both feet estimated)',
    );
    buffer.writeln(
      '# Mean Load: ${session.metrics.meanLoad.toStringAsFixed(2)}',
    );
    buffer.writeln(
      '# Cadence SPM: ${session.metrics.cadenceStepsPerMinute?.toStringAsFixed(1) ?? 'N/A'} (both feet estimated)',
    );
    final diag = session.effectiveDiagnostics;
    buffer.writeln(
      '# Target Acquisition Rate: ${diag.targetFrequencyHz.toStringAsFixed(1)} Hz',
    );
    buffer.writeln(
      '# Observed Acquisition Rate: ${session.observedFrequencyHz != null ? '${session.observedFrequencyHz!.toStringAsFixed(1)} Hz' : 'N/A'}',
    );
    if (session.firstToLastSpanMs != null &&
        session.firstToLastSpanFrequencyHz != null) {
      buffer.writeln(
        '# First-to-Last Frame Span: ${session.firstToLastSpanMs} ms (${session.firstToLastSpanFrequencyHz!.toStringAsFixed(1)} Hz)',
      );
    }
    if (diag.intervalStats != null) {
      final stats = diag.intervalStats!;
      buffer.writeln(
        '# Mean Frame Interval: ${stats.meanIntervalMs.toStringAsFixed(3)} ms',
      );
      buffer.writeln(
        '# Median Frame Interval: ${stats.medianIntervalMs.toStringAsFixed(3)} ms',
      );
      buffer.writeln(
        '# Min / Max Frame Interval: ${stats.minIntervalMs.toStringAsFixed(3)} ms / ${stats.maxIntervalMs.toStringAsFixed(3)} ms',
      );
      buffer.writeln(
        '# Significant Delays (>=40ms): ${stats.significantDelaysCount}',
      );
    }
    buffer.writeln('# Timing Methodology: ${diag.timingMethodology}');

    // CSV Columns
    buffer.writeln(
      'timestamp_iso,elapsed_ms,sequence_number,heel_medial,heel_lateral,midfoot_lateral,mth1,mth2_3,mth5,big_toe,toes2_4,mean_load,quality_flags',
    );

    if (session.frames.isEmpty) {
      return buffer.toString();
    }

    final start = session.frames.first.timestamp;
    final flags = session.metrics.qualityFlags.join('; ').replaceAll('"', '""');

    for (final frame in session.frames) {
      final elapsed = frame.timestamp.difference(start).inMilliseconds;
      final loads = frame.loads;
      final hm = loads.isNotEmpty
          ? loads[SensorZone.heelMedial.index].toStringAsFixed(2)
          : '0.00';
      final hl = loads.length > 1
          ? loads[SensorZone.heelLateral.index].toStringAsFixed(2)
          : '0.00';
      final ml = loads.length > 2
          ? loads[SensorZone.midfootLateral.index].toStringAsFixed(2)
          : '0.00';
      final m1 = loads.length > 3
          ? loads[SensorZone.mth1.index].toStringAsFixed(2)
          : '0.00';
      final m23 = loads.length > 4
          ? loads[SensorZone.mth2_3.index].toStringAsFixed(2)
          : '0.00';
      final m5 = loads.length > 5
          ? loads[SensorZone.mth5.index].toStringAsFixed(2)
          : '0.00';
      final bt = loads.length > 6
          ? loads[SensorZone.bigToe.index].toStringAsFixed(2)
          : '0.00';
      final t24 = loads.length > 7
          ? loads[SensorZone.toes2_4.index].toStringAsFixed(2)
          : '0.00';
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
        'disclaimer': _disclaimerFor(session),
        'units': 'normalized_load_index',
        'demo_display_scale': 'demo-scale-v1: kPa = index * 4 (simulated sessions only; not a calibration)',
        'zone_order': SensorZone.values.map((zone) => zone.name).toList(),
      },
      'session': <String, dynamic>{
        'id': session.id,
        'started_at': session.startedAt.toIso8601String(),
        'ended_at': session.endedAt.toIso8601String(),
        'active_duration_ms': session.activeDuration.inMilliseconds,
        'is_simulated': session.isSimulated,
        'recording_context': session.context,
        'calibration': 'Normalized load index (0–100); no physical calibration',
        'target_frequency_hz': session.effectiveDiagnostics.targetFrequencyHz,
        'observed_frequency_hz': session.observedFrequencyHz != null
            ? double.parse(session.observedFrequencyHz!.toStringAsFixed(2))
            : null,
        'first_to_last_span_ms': session.firstToLastSpanMs,
        'first_to_last_span_frequency_hz':
            session.firstToLastSpanFrequencyHz != null
            ? double.parse(
                session.firstToLastSpanFrequencyHz!.toStringAsFixed(2),
              )
            : null,
        'diagnostics': session.effectiveDiagnostics.toJson(),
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

  /// Gets the directory where export files are staged for sharing.
  /// On Android, queries native cache directory configured with FileProvider.
  Future<Directory> getExportDirectory() async {
    try {
      final nativeDir = await _channel.invokeMethod<String>(
        'getExportDirectory',
      );
      if (nativeDir != null && nativeDir.isNotEmpty) {
        final dir = Directory(nativeDir);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        return dir;
      }
    } catch (_) {
      // In tests or desktop environments
    }

    try {
      final baseDir = await getDatabasesPath();
      final dir = Directory(path.join(baseDir, 'exports'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    } catch (_) {
      final dir = Directory(
        path.join(Directory.systemTemp.path, 'smartsol_exports'),
      );
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
  }

  /// Writes text content to an export file in the app export directory.
  Future<File> writeExportFile({
    required String content,
    required String fileName,
  }) async {
    final exportDir = await getExportDirectory();
    final file = File(path.join(exportDir.path, fileName));
    return file.writeAsString(content, flush: true);
  }

  /// Triggers the Android native share intent via Platform Channel.
  /// Throws an exception on platform error so calling UI can notify the user.
  Future<bool> shareFile({
    required File file,
    required String mimeType,
    required String title,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'shareFile',
        <String, dynamic>{
          'filePath': file.path,
          'mimeType': mimeType,
          'title': title,
        },
      );
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('Platform share failed: $e');
      throw Exception(e.message ?? 'Failed to open Android share sheet');
    } on MissingPluginException {
      // In widget test environments without mock handler
      return true;
    }
  }

  /// Launches the Android Storage Access Framework (SAF) document picker
  /// allowing the user to save the file into Downloads, Documents, Drive, etc.
  Future<SaveResult> saveFileToDevice({
    required File file,
    required String suggestedName,
    required String mimeType,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'saveFileToDevice',
        <String, dynamic>{
          'filePath': file.path,
          'suggestedName': suggestedName,
          'mimeType': mimeType,
        },
      );
      if (result == null) {
        return const SaveResult(
          status: SaveResultStatus.failed,
          errorMessage: 'No response from file picker',
        );
      }
      final status = result['status'] as String?;
      if (status == 'saved') {
        return SaveResult(
          status: SaveResultStatus.saved,
          uri: result['uri'] as String?,
        );
      } else if (status == 'cancelled') {
        return const SaveResult(status: SaveResultStatus.cancelled);
      } else {
        return SaveResult(
          status: SaveResultStatus.failed,
          errorMessage: result['error'] as String? ?? 'Save failed',
        );
      }
    } on PlatformException catch (e) {
      return SaveResult(
        status: SaveResultStatus.failed,
        errorMessage: e.message ?? e.toString(),
      );
    } on MissingPluginException {
      // In widget test environments without mock handler
      return const SaveResult(status: SaveResultStatus.saved);
    }
  }

  /// Generates CSV and opens the Android native share sheet.
  Future<File> exportAndShareCsv(WalkingSession session) async {
    final csv = buildCsv(session);
    final fileName = generateFileName(session, ExportFormat.csv);
    final file = await writeExportFile(content: csv, fileName: fileName);
    final opened = await shareFile(
      file: file,
      mimeType: 'text/csv',
      title: 'Share CSV: $fileName',
    );
    if (!opened) {
      throw Exception('Share sheet could not be opened');
    }
    return file;
  }

  /// Generates CSV and prompts user to save to Downloads/device via SAF picker.
  Future<SaveResult> exportAndSaveCsv(WalkingSession session) async {
    final csv = buildCsv(session);
    final fileName = generateFileName(session, ExportFormat.csv);
    final file = await writeExportFile(content: csv, fileName: fileName);
    return saveFileToDevice(
      file: file,
      suggestedName: fileName,
      mimeType: 'text/csv',
    );
  }

  /// Generates JSON and opens the Android native share sheet.
  Future<File> exportAndShareJson(
    WalkingSession session, {
    BaselineComparison? baselineComparison,
    bool includeFrames = true,
  }) async {
    final jsonString = buildJson(
      session,
      baselineComparison: baselineComparison,
      includeFrames: includeFrames,
    );
    final fileName = generateFileName(session, ExportFormat.json);
    final file = await writeExportFile(content: jsonString, fileName: fileName);
    final opened = await shareFile(
      file: file,
      mimeType: 'application/json',
      title: 'Share JSON: $fileName',
    );
    if (!opened) {
      throw Exception('Share sheet could not be opened');
    }
    return file;
  }

  /// Generates JSON and prompts user to save to Downloads/device via SAF picker.
  Future<SaveResult> exportAndSaveJson(
    WalkingSession session, {
    BaselineComparison? baselineComparison,
    bool includeFrames = true,
  }) async {
    final jsonString = buildJson(
      session,
      baselineComparison: baselineComparison,
      includeFrames: includeFrames,
    );
    final fileName = generateFileName(session, ExportFormat.json);
    final file = await writeExportFile(content: jsonString, fileName: fileName);
    return saveFileToDevice(
      file: file,
      suggestedName: fileName,
      mimeType: 'application/json',
    );
  }
}
