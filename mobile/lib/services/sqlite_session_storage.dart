import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/sensor_frame.dart';
import '../models/gait_analysis.dart';
import '../models/sensor_zone.dart';
import '../models/session_metrics.dart';
import '../models/session_pipeline_diagnostics.dart';
import '../models/walking_session.dart';
import 'session_storage.dart';

class SqliteSessionStorage implements SessionStorage {
  Database? _database;

  @override
  Future<void> initialize() async {
    await _db;
  }

  Future<Database> get _db async {
    if (_database != null) return _database!;
    final databasesPath = await getDatabasesPath();
    _database = await openDatabase(
      path.join(databasesPath, 'smartsol.db'),
      version: 4,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            started_at_ms INTEGER NOT NULL,
            ended_at_ms INTEGER NOT NULL,
            active_duration_ms INTEGER NOT NULL,
            is_simulated INTEGER NOT NULL,
            sample_count INTEGER NOT NULL,
            estimated_steps INTEGER NOT NULL,
            cadence_spm REAL,
            average_json TEXT NOT NULL,
            minimum_json TEXT NOT NULL,
            maximum_json TEXT NOT NULL,
            regional_json TEXT NOT NULL,
            quality_json TEXT NOT NULL,
            gait_json TEXT NOT NULL,
            context_json TEXT NOT NULL DEFAULT '{}',
            diagnostics_json TEXT NOT NULL DEFAULT '{}'
          )
        ''');
        await database.execute('''
          CREATE TABLE frames (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_id INTEGER NOT NULL,
            offset_ms INTEGER NOT NULL,
            sequence INTEGER NOT NULL,
            loads_json TEXT NOT NULL,
            FOREIGN KEY(session_id) REFERENCES sessions(id) ON DELETE CASCADE
          )
        ''');
        await database.execute(
          'CREATE INDEX frames_session_sequence ON frames(session_id, sequence)',
        );
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 4) {
          await database.execute(
            "ALTER TABLE sessions ADD COLUMN context_json TEXT NOT NULL DEFAULT '{}'",
          );
        }
        if (oldVersion < 2) {
          await database.execute(
            "ALTER TABLE sessions ADD COLUMN gait_json TEXT NOT NULL DEFAULT '{}'",
          );
        }
        if (oldVersion < 3) {
          await database.execute(
            "ALTER TABLE sessions ADD COLUMN diagnostics_json TEXT NOT NULL DEFAULT '{}'",
          );
        }
      },
    );
    return _database!;
  }

  @override
  Future<WalkingSession> save(WalkingSession session) async {
    final database = await _db;
    final metrics = session.metrics;
    final row = <String, Object?>{
      'started_at_ms': session.startedAt.millisecondsSinceEpoch,
      'ended_at_ms': session.endedAt.millisecondsSinceEpoch,
      'active_duration_ms': session.activeDuration.inMilliseconds,
      'is_simulated': session.isSimulated ? 1 : 0,
      'sample_count': metrics.sampleCount,
      'estimated_steps': metrics.estimatedSteps,
      'cadence_spm': metrics.cadenceStepsPerMinute,
      'average_json': _zoneMapJson(metrics.averageByZone),
      'minimum_json': _zoneMapJson(metrics.minimumByZone),
      'maximum_json': _zoneMapJson(metrics.maximumByZone),
      'regional_json': jsonEncode(metrics.regionalLoadIndices),
      'quality_json': jsonEncode(metrics.qualityFlags),
      'gait_json': jsonEncode(metrics.gaitAnalysis.toJson()),
      'context_json': jsonEncode(session.context),
      'diagnostics_json': jsonEncode(session.effectiveDiagnostics.toJson()),
    };

    late final int id;
    await database.transaction((transaction) async {
      if (session.id == null) {
        id = await transaction.insert('sessions', row);
      } else {
        id = session.id!;
        await transaction.update(
          'sessions',
          row,
          where: 'id = ?',
          whereArgs: [id],
        );
        await transaction.delete(
          'frames',
          where: 'session_id = ?',
          whereArgs: [id],
        );
      }

      final batch = transaction.batch();
      for (final frame in session.frames) {
        batch.insert('frames', <String, Object?>{
          'session_id': id,
          'offset_ms': frame.timestamp
              .difference(session.startedAt)
              .inMilliseconds,
          'sequence': frame.sequence,
          'loads_json': jsonEncode(frame.loads),
        });
      }
      await batch.commit(noResult: true);
    });
    return session.withId(id);
  }

  @override
  Future<List<WalkingSession>> fetchSummaries() async {
    final database = await _db;
    final rows = await database.query(
      'sessions',
      orderBy: 'started_at_ms DESC',
    );
    return rows.map((row) => _sessionFromRow(row)).toList(growable: false);
  }

  @override
  Future<WalkingSession?> load(int id) async {
    final database = await _db;
    final rows = await database.query(
      'sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    final summary = _sessionFromRow(rows.single);
    final frameRows = await database.query(
      'frames',
      where: 'session_id = ?',
      whereArgs: [id],
      orderBy: 'sequence ASC',
    );
    final frames = frameRows
        .map((row) {
          final loads =
              (jsonDecode(row['loads_json']! as String) as List<dynamic>)
                  .map((value) => (value as num).toDouble())
                  .toList(growable: false);
          return SensorFrame(
            timestamp: summary.startedAt.add(
              Duration(milliseconds: row['offset_ms']! as int),
            ),
            sequence: row['sequence']! as int,
            loads: loads,
            isSimulated: summary.isSimulated,
          );
        })
        .toList(growable: false);
    return WalkingSession(
      id: summary.id,
      startedAt: summary.startedAt,
      endedAt: summary.endedAt,
      activeDuration: summary.activeDuration,
      isSimulated: summary.isSimulated,
      frames: frames,
      metrics: summary.metrics,
      diagnostics: summary.diagnostics,
      context: summary.context,
    );
  }

  @override
  Future<void> delete(int id) async {
    final database = await _db;
    await database.transaction((transaction) async {
      await transaction.delete(
        'frames',
        where: 'session_id = ?',
        whereArgs: [id],
      );
      await transaction.delete('sessions', where: 'id = ?', whereArgs: [id]);
    });
  }

  @override
  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }

  WalkingSession _sessionFromRow(Map<String, Object?> row) {
    final metrics = SessionMetrics(
      sampleCount: row['sample_count']! as int,
      estimatedSteps: row['estimated_steps']! as int,
      cadenceStepsPerMinute: (row['cadence_spm'] as num?)?.toDouble(),
      averageByZone: _zoneMapFromJson(row['average_json']! as String),
      minimumByZone: _zoneMapFromJson(row['minimum_json']! as String),
      maximumByZone: _zoneMapFromJson(row['maximum_json']! as String),
      regionalLoadIndices: _numberMapFromJson(row['regional_json']! as String),
      qualityFlags: (jsonDecode(
        row['quality_json']! as String,
      ) as List<dynamic>).cast<String>(),
      gaitAnalysis: GaitAnalysis.fromJson(
        jsonDecode((row['gait_json'] as String?) ?? '{}')
            as Map<String, dynamic>,
      ),
    );
    final rawDiag = row['diagnostics_json'] as String?;
    SessionPipelineDiagnostics? diag;
    if (rawDiag != null && rawDiag.isNotEmpty && rawDiag != '{}') {
      try {
        diag = SessionPipelineDiagnostics.fromJson(
          jsonDecode(rawDiag) as Map<String, dynamic>,
        );
      } catch (_) {
        diag = null;
      }
    }
    return WalkingSession(
      id: row['id']! as int,
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        row['started_at_ms']! as int,
      ),
      endedAt: DateTime.fromMillisecondsSinceEpoch(row['ended_at_ms']! as int),
      activeDuration: Duration(milliseconds: row['active_duration_ms']! as int),
      isSimulated: (row['is_simulated']! as int) == 1,
      frames: const <SensorFrame>[],
      metrics: metrics,
      diagnostics: diag,
      context: Map<String, String>.from(
        jsonDecode(row['context_json'] as String? ?? '{}') as Map,
      ),
    );
  }

  String _zoneMapJson(Map<SensorZone, double> values) =>
      jsonEncode(<String, double>{
        for (final zone in SensorZone.values) zone.name: values[zone] ?? 0,
      });

  Map<SensorZone, double> _zoneMapFromJson(String source) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    return <SensorZone, double>{
      for (final zone in SensorZone.values)
        zone: ((decoded[zone.name] ?? 0) as num).toDouble(),
    };
  }

  Map<String, double> _numberMapFromJson(String source) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    return decoded.map(
      (key, value) => MapEntry(key, (value as num).toDouble()),
    );
  }
}
