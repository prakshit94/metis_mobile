import 'dart:convert';

import '../../services/backend_configuration.dart';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

/// SQLite commits every sample before it becomes eligible for upload.
class TrackingStore {
  TrackingStore({this.databasePath, DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final String backend = BackendConfiguration.current;
  final DateTime Function() _now;
  final String? databasePath;
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Database? _db;
  Future<Database> get db async => _db ??= await openDatabase(
    databasePath ??
        path.join(
          await getDatabasesPath(),
          BackendConfiguration.trackingDatabase(backend),
        ),
    version: 4,
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 4) await _createSyncedCache(db);
      if (oldVersion < 2) {
        await db.execute('ALTER TABLE journeys ADD COLUMN started TEXT');
      }
      if (oldVersion < 3) {
        await db.execute('ALTER TABLE journeys ADD COLUMN sync_error TEXT');
        await db.execute('ALTER TABLE journeys ADD COLUMN last_location TEXT');
      }
    },
    onCreate: (db, _) async {
      await _createSyncedCache(db);
      await db.execute(
        'CREATE TABLE samples (id TEXT PRIMARY KEY, owner TEXT NOT NULL, trip TEXT NOT NULL, payload TEXT NOT NULL)',
      );
      await db.execute('CREATE INDEX sample_trip ON samples(owner, trip)');
      await db.execute(
        'CREATE TABLE journeys (trip TEXT PRIMARY KEY, owner TEXT NOT NULL, capturing INTEGER NOT NULL, ending TEXT, error TEXT, started TEXT, sync_error TEXT, last_location TEXT)',
      );
    },
  );
  static Future<void> _createSyncedCache(DatabaseExecutor db) async {
    await db.execute(
      'CREATE TABLE synced_samples (id TEXT PRIMARY KEY, owner TEXT NOT NULL, trip TEXT NOT NULL, payload TEXT NOT NULL, recorded_at INTEGER NOT NULL, synced_at TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE INDEX synced_sample_day ON synced_samples(recorded_at)',
    );
    await db.execute(
      'CREATE INDEX synced_sample_trip ON synced_samples(owner, trip)',
    );
  }

  int get _todayStart {
    final now = _now().toLocal();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).toUtc().millisecondsSinceEpoch;
  }

  /// Only acknowledged copies expire; unacknowledged outbox rows are never aged out.
  Future<void> pruneAcknowledged() async {
    await (await db).delete(
      'synced_samples',
      where: 'recorded_at < ?',
      whereArgs: [_todayStart],
    );
  }

  Future<int> syncedToday(String owner, String trip) async {
    await pruneAcknowledged();
    return Sqflite.firstIntValue(
          await (await db).rawQuery(
            'SELECT COUNT(*) FROM synced_samples WHERE owner = ? AND trip = ?',
            [owner, trip],
          ),
        ) ??
        0;
  }

  Future<int> localLogCount(String owner, String trip) async {
    await pruneAcknowledged();
    return Sqflite.firstIntValue(
          await (await db).rawQuery(
            'SELECT (SELECT COUNT(*) FROM samples WHERE owner = ? AND trip = ?) + (SELECT COUNT(*) FROM synced_samples WHERE owner = ? AND trip = ?)',
            [owner, trip, owner, trip],
          ),
        ) ??
        0;
  }

  Future<List<Map<String, dynamic>>> localLogs(
    String owner,
    String trip, {
    int page = 1,
  }) async {
    await pruneAcknowledged();
    final rows = await (await db).rawQuery(
      'SELECT payload, NULL AS synced_at, 0 AS priority, rowid AS sequence FROM samples WHERE owner = ? AND trip = ? '
      'UNION ALL SELECT payload, synced_at, 1 AS priority, recorded_at AS sequence FROM synced_samples WHERE owner = ? AND trip = ? '
      'ORDER BY priority, sequence DESC LIMIT 200 OFFSET ?',
      [owner, trip, owner, trip, (page - 1) * 200],
    );
    return rows
        .map(
          (row) => <String, dynamic>{
            ...Map<String, dynamic>.from(jsonDecode(row['payload'] as String)),
            'local_synced_at': row['synced_at'],
          },
        )
        .toList();
  }

  Future<void> start(String owner, String trip, {DateTime? startedAt}) async {
    await (await db).transaction((txn) async {
      final active = await txn.query(
        'journeys',
        where: 'owner = ? AND trip != ? AND capturing = 1',
        whereArgs: [owner, trip],
      );
      if (active.isNotEmpty) {
        throw StateError('Stop the active trip on this device first.');
      }
      await txn.insert('journeys', {
        'trip': trip,
        'owner': owner,
        'capturing': 1,
        'started': startedAt?.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<List<Map<String, Object?>>> journeys(String owner) async =>
      (await db).query('journeys', where: 'owner = ?', whereArgs: [owner]);
  Future<void> append(
    String owner,
    String trip,
    Map<String, dynamic> sample,
  ) async {
    await (await db).transaction((txn) async {
      final rows = await txn.query(
        'journeys',
        where: 'owner = ? AND trip = ? AND capturing = 1',
        whereArgs: [owner, trip],
      );
      if (rows.isEmpty) return;
      await txn.insert('samples', {
        'id': sample['client_id'],
        'owner': owner,
        'trip': trip,
        'payload': jsonEncode(sample),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      if (sample['event'] == 'location') {
        await txn.update(
          'journeys',
          {'last_location': sample['recorded_at'], 'error': null},
          where: 'owner = ? AND trip = ?',
          whereArgs: [owner, trip],
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> batch(String owner, String trip) async {
    final rows = await (await db).query(
      'samples',
      where: 'owner = ? AND trip = ?',
      whereArgs: [owner, trip],
      orderBy: 'rowid',
      limit: 50,
    );
    return rows
        .map(
          (r) => Map<String, dynamic>.from(jsonDecode(r['payload'] as String)),
        )
        .toList();
  }

  Future<void> acknowledge(
    String owner,
    String trip,
    List<Map<String, dynamic>> samples,
  ) async {
    final database = await db;
    final cutoff = _todayStart;
    final syncedAt = _now().toUtc().toIso8601String();
    await database.transaction((txn) async {
      for (final sample in samples) {
        final rows = await txn.query(
          'samples',
          where: 'owner = ? AND trip = ? AND id = ?',
          whereArgs: [owner, trip, sample['client_id']],
        );
        if (rows.isEmpty) continue;
        final row = rows.single;
        final recorded = DateTime.parse(
          jsonDecode(row['payload'] as String)['recorded_at'] as String,
        ).toUtc().millisecondsSinceEpoch;
        if (recorded >= cutoff) {
          await txn.insert('synced_samples', {
            'id': row['id'],
            'owner': owner,
            'trip': trip,
            'payload': row['payload'],
            'recorded_at': recorded,
            'synced_at': syncedAt,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        await txn.delete(
          'samples',
          where: 'owner = ? AND trip = ? AND id = ?',
          whereArgs: [owner, trip, sample['client_id']],
        );
      }
      await txn.delete(
        'synced_samples',
        where: 'recorded_at < ?',
        whereArgs: [cutoff],
      );
    });
  }

  Future<void> end(String owner, String trip, Map<String, dynamic> data) async {
    await (await db).transaction((txn) async {
      final journeys = await txn.query(
        'journeys',
        where: 'owner = ? AND trip = ? AND capturing = 1',
        whereArgs: [owner, trip],
      );
      if (journeys.isEmpty) {
        return; // Preserve the original idempotent end request.
      }
      var endedAt = DateTime.now().toUtc();
      for (final row in await txn.query(
        'samples',
        columns: ['payload'],
        where: 'owner = ? AND trip = ?',
        whereArgs: [owner, trip],
      )) {
        final at = DateTime.parse(
          jsonDecode(row['payload'] as String)['recorded_at'] as String,
        ).toUtc();
        if (at.isAfter(endedAt)) endedAt = at;
      }
      await txn.update(
        'journeys',
        {
          'capturing': 0,
          'ending': jsonEncode({
            ...data,
            'ended_at': endedAt.toIso8601String(),
          }),
        },
        where: 'owner = ? AND trip = ?',
        whereArgs: [owner, trip],
      );
    });
  }

  Future<void> finish(String owner, String trip) async {
    await (await db).delete(
      'journeys',
      where: 'owner = ? AND trip = ?',
      whereArgs: [owner, trip],
    );
  }

  Future<int> pending(String owner, String trip) async =>
      Sqflite.firstIntValue(
        await (await db).rawQuery(
          'SELECT COUNT(*) FROM samples WHERE owner = ? AND trip = ?',
          [owner, trip],
        ),
      ) ??
      0;
  Future<void> syncFailure(String owner, String trip, String? message) async {
    await (await db).update(
      'journeys',
      {'sync_error': message},
      where: 'owner = ? AND trip = ?',
      whereArgs: [owner, trip],
    );
  }

  Future<void> failure(String owner, String trip, String? message) async {
    await (await db).update(
      'journeys',
      {'error': message},
      where: 'owner = ? AND trip = ?',
      whereArgs: [owner, trip],
    );
  }
}
