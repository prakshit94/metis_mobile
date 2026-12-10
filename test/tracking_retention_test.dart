import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:metis_mobile/features/tracking/tracking_store.dart';

void main() {
  late Directory directory;
  late TrackingStore store;
  late DateTime now;
  setUpAll(() {
    sqfliteFfiInit();
    sqlite.databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('metis-retention-');
    now = DateTime(2026, 12, 8, 12);
    store = TrackingStore(
      databasePath: '${directory.path}/tracking.db',
      now: () => now,
    );
    await store.start('owner', 'trip');
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });
  Future<void> append(String id, DateTime at) => store.append('owner', 'trip', {
    'client_id': id,
    'event': 'heartbeat',
    'recorded_at': at.toUtc().toIso8601String(),
  });

  test(
    'keeps today confirmed, removes older confirmed, preserves older unsynced',
    () async {
      await append('old-confirmed', DateTime(2026, 12, 7, 23, 59));
      await append('today-confirmed', DateTime(2026, 12, 8, 0, 1));
      await append('old-pending', DateTime(2026, 12, 6));
      final batch = await store.batch('owner', 'trip');
      await store.acknowledge('owner', 'trip', batch.take(2).toList());
      expect(await store.pending('owner', 'trip'), 1);
      expect(await store.syncedToday('owner', 'trip'), 1);
      final local = await store.localLogs('owner', 'trip');
      expect(local.map((s) => s['client_id']), [
        'old-pending',
        'today-confirmed',
      ]);
      expect(local.first['local_synced_at'], null);
      expect(local.last['local_synced_at'], isNotNull);
      expect(await store.localLogCount('owner', 'trip'), 2);
    },
  );
  test(
    'midnight cleanup removes only acknowledged cache after trip completion',
    () async {
      await append('today', now);
      await append('pending', now);
      await store.acknowledge(
        'owner',
        'trip',
        (await store.batch('owner', 'trip')).take(1).toList(),
      );
      await store.finish('owner', 'trip');
      now = DateTime(2026, 12, 9, 0, 1);
      await store.pruneAcknowledged();
      expect(await store.syncedToday('owner', 'trip'), 0);
      expect(await store.pending('owner', 'trip'), 1);
      expect(
        (await store.localLogs('owner', 'trip')).single['client_id'],
        'pending',
      );
    },
  );
  test(
    'confirmed status survives database reopen and is account scoped',
    () async {
      await append('today', now);
      await store.acknowledge(
        'owner',
        'trip',
        await store.batch('owner', 'trip'),
      );
      final file = store.databasePath;
      await store.close();
      store = TrackingStore(databasePath: file, now: () => now);
      expect(await store.syncedToday('owner', 'trip'), 1);
      expect(
        (await store.localLogs('owner', 'trip')).single['local_synced_at'],
        now.toUtc().toIso8601String(),
      );
      expect(await store.localLogs('another-owner', 'trip'), isEmpty);
      expect(await store.syncedToday('another-owner', 'trip'), 0);
    },
  );
  test('version 3 upgrade preserves pending samples', () async {
    await store.close();
    final file = '${directory.path}/version3.db';
    final legacy = await sqlite.openDatabase(
      file,
      version: 3,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE samples (id TEXT PRIMARY KEY, owner TEXT, trip TEXT, payload TEXT)',
        );
        await db.execute(
          'CREATE TABLE journeys (trip TEXT PRIMARY KEY, owner TEXT, capturing INTEGER, ending TEXT, error TEXT, started TEXT, sync_error TEXT, last_location TEXT)',
        );
        await db.insert('samples', {
          'id': 'legacy',
          'owner': 'owner',
          'trip': 'trip',
          'payload': '{"client_id":"legacy","recorded_at":"2026-12-08T01:00:00Z","event":"heartbeat"}',
        });
      },
    );
    await legacy.close();
    store = TrackingStore(databasePath: file, now: () => now);
    expect(await store.pending('owner', 'trip'), 1);
    await store.acknowledge(
      'owner',
      'trip',
      await store.batch('owner', 'trip'),
    );
    expect(await store.pending('owner', 'trip'), 0);
    expect(await store.syncedToday('owner', 'trip'), 1);
  });
}
