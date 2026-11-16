import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/sensor_frame.dart';

class RecordingDraft {
  const RecordingDraft({
    required this.startedAt,
    required this.activeDuration,
    required this.isSimulated,
    required this.frames,
    this.context = const {},
  });
  final Map<String, String> context;
  final DateTime startedAt;
  final Duration activeDuration;
  final bool isSimulated;
  final List<SensorFrame> frames;
}

abstract class RecordingDraftStore {
  Future<RecordingDraft?> load();
  Future<void> checkpoint(RecordingDraft draft);
  Future<void> clear();
  Future<void> close();
}

/// Separate recovery database; completed-session schema and history are untouched.
/// Each checkpoint atomically commits new frames and matching active duration.
class SqliteRecordingDraftStore implements RecordingDraftStore {
  Database? _database;
  Future<Database> get _db async => _database ??= await openDatabase(
    path.join(await getDatabasesPath(), 'smartsol_recovery.db'),
    version: 2,
    onUpgrade: (db, old, _) async {
      if (old < 2) {
        await db.execute(
          "ALTER TABLE draft ADD COLUMN context TEXT NOT NULL DEFAULT '{}'",
        );
      }
    },
    onCreate: (db, _) async {
      await db.execute(
        'CREATE TABLE draft (id INTEGER PRIMARY KEY, started INTEGER, active_ms INTEGER, simulated INTEGER, context TEXT)',
      );
      await db.execute(
        'CREATE TABLE samples (position INTEGER PRIMARY KEY, timestamp INTEGER, sequence INTEGER, loads TEXT)',
      );
    },
  );

  @override
  Future<void> checkpoint(RecordingDraft draft) async {
    final db = await _db;
    await db.transaction((tx) async {
      final rows = await tx.query('draft');
      if (rows.isEmpty ||
          rows.first['started'] != draft.startedAt.microsecondsSinceEpoch) {
        await tx.delete('samples');
      }
      final count =
          Sqflite.firstIntValue(
            await tx.rawQuery('SELECT COUNT(*) FROM samples'),
          ) ??
          0;
      if (count > draft.frames.length) {
        throw StateError('Checkpoint cannot truncate a recording.');
      }
      final batch = tx.batch();
      for (var i = count; i < draft.frames.length; i++) {
        final frame = draft.frames[i];
        batch.insert('samples', {
          'position': i,
          'timestamp': frame.timestamp.microsecondsSinceEpoch,
          'sequence': frame.sequence,
          'loads': jsonEncode(frame.loads),
        });
      }
      batch.insert('draft', {
        'id': 1,
        'started': draft.startedAt.microsecondsSinceEpoch,
        'active_ms': draft.activeDuration.inMilliseconds,
        'simulated': draft.isSimulated ? 1 : 0,
        'context': jsonEncode(draft.context),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<RecordingDraft?> load() async {
    final db = await _db;
    final rows = await db.query('draft');
    if (rows.isEmpty) return null;
    final row = rows.single;
    final samples = await db.query('samples', orderBy: 'position');
    final simulated = row['simulated'] == 1;
    return RecordingDraft(
      startedAt: DateTime.fromMicrosecondsSinceEpoch(row['started']! as int),
      activeDuration: Duration(milliseconds: row['active_ms']! as int),
      isSimulated: simulated,
      context: Map<String, String>.from(
        jsonDecode(row['context'] as String? ?? '{}') as Map,
      ),
      frames: samples
          .map(
            (sample) => SensorFrame(
              timestamp: DateTime.fromMicrosecondsSinceEpoch(
                sample['timestamp']! as int,
              ),
              sequence: sample['sequence']! as int,
              loads: (jsonDecode(sample['loads']! as String) as List)
                  .map((v) => (v as num).toDouble())
                  .toList(),
              isSimulated: simulated,
            ),
          )
          .toList(growable: false),
    );
  }

  @override
  Future<void> clear() async {
    final db = await _db;
    await db.transaction((tx) async {
      await tx.delete('samples');
      await tx.delete('draft');
    });
  }

  @override
  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
