import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:metis_mobile/features/tracking/tracking_store.dart';
import 'package:metis_mobile/features/tracking/tracking_sync.dart';
import 'package:metis_mobile/services/api_service.dart';

class UploadApi extends ApiService {
  bool offline = false;
  int? failAt;
  final batches = <List<String>>[];
  final owners = <String?>[];
  final ended = <String>[];
  @override
  Future<void> uploadLocations(
    String id,
    List<Map<String, dynamic>> samples, {
    String? owner,
  }) async {
    if (offline || batches.length == failAt) {
      throw StateError('network interrupted');
    }
    batches.add(samples.map((s) => s['client_id'] as String).toList());
    owners.add(owner);
  }

  @override
  Future<void> tripAction(
    String id,
    String action,
    Map<String, dynamic> data, {
    String? owner,
  }) async {
    if (offline) throw StateError('offline');
    ended.add(id);
  }
}

class LostAcknowledgementStore extends TrackingStore {
  LostAcknowledgementStore({required super.databasePath});
  bool loseOnce = true;
  @override
  Future<void> acknowledge(
    String owner,
    String trip,
    List<Map<String, dynamic>> samples,
  ) async {
    if (loseOnce) {
      loseOnce = false;
      throw StateError('process stopped before local acknowledgement');
    }
    await super.acknowledge(owner, trip, samples);
  }
}

void main() {
  late Directory folder;
  late TrackingStore store;
  setUpAll(() {
    sqfliteFfiInit();
    sqlite.databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('metis-outbox-');
    store = TrackingStore(databasePath: '${folder.path}/tracking.db');
    await store.start('user-a', 'trip-a');
  });
  tearDown(() async {
    await store.close();
    await folder.delete(recursive: true);
  });
  Future<void> samples(int count) async {
    for (var i = 0; i < count; i++) {
      await store.append('user-a', 'trip-a', {
        'client_id': 'sample-$i',
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
        'event': 'heartbeat',
      });
    }
  }

  test(
    'persist across reopen, retain offline, then upload batches 50/50/23',
    () async {
      await samples(123);
      final dbPath = store.databasePath;
      await store.close();
      store = TrackingStore(databasePath: dbPath);
      final api = UploadApi()..offline = true;
      final sync = TrackingSync(store, api);
      await sync.flush('user-a');
      expect(await store.pending('user-a', 'trip-a'), 123);
      api.offline = false;
      await sync.flush('user-a');
      expect(api.batches.map((b) => b.length).toList(), [50, 50, 23]);
      expect(api.owners, everyElement('user-a'));
      expect(await store.pending('user-a', 'trip-a'), 0);
    },
  );
  test('failure halfway retains unacknowledged UUIDs and resumes', () async {
    await samples(101);
    final api = UploadApi()..failAt = 1;
    final sync = TrackingSync(store, api);
    await sync.flush('user-a');
    expect(await store.pending('user-a', 'trip-a'), 51);
    expect(
      (await store.batch('user-a', 'trip-a')).first['client_id'],
      'sample-50',
    );
    api.failAt = null;
    await sync.flush('user-a');
    expect(api.batches.map((b) => b.length).toList(), [50, 50, 1]);
  });
  test(
    'offline end freezes capture and sends all logs before server end',
    () async {
      await samples(51);
      await store.end('user-a', 'trip-a', {'end_odometer_km': 110});
      final original = (await store.journeys('user-a')).single['ending'];
      await store.end('user-a', 'trip-a', {'end_odometer_km': 999});
      expect((await store.journeys('user-a')).single['ending'], original);
      await samples(52);
      expect(await store.pending('user-a', 'trip-a'), 51);
      final api = UploadApi()..offline = true;
      final sync = TrackingSync(store, api);
      await sync.flush('user-a');
      expect(api.ended, isEmpty);
      api.offline = false;
      await sync.flush('user-a');
      expect(api.batches.map((b) => b.length).toList(), [50, 1]);
      expect(api.ended, ['trip-a']);
      expect(await store.journeys('user-a'), isEmpty);
    },
  );
  test('queue is isolated by account and simultaneous flush does not duplicate work', () async {
    await samples(51);
    final api = UploadApi();
    final sync = TrackingSync(store, api);
    await sync.flush('user-b');
    expect(api.batches, isEmpty);
    await Future.wait([sync.flush('user-a'), sync.flush('user-a')]);
    expect(api.batches.map((b) => b.length).toList(), [50, 1]);
  });
  test('replays the same UUIDs if server accepts but local acknowledgement is lost', () async {
    final dbPath = store.databasePath;
    await store.close();
    store = LostAcknowledgementStore(databasePath: dbPath!);
    await samples(2);
    final api = UploadApi();
    final sync = TrackingSync(store, api);
    await sync.flush('user-a');
    expect(await store.pending('user-a', 'trip-a'), 2);
    await sync.flush('user-a');
    expect(api.batches.length, 2);
    expect(api.batches.first, api.batches.last);
    expect(await store.pending('user-a', 'trip-a'), 0);
  });
  test(
    'acknowledging a batch does not delete samples captured during upload',
    () async {
      await samples(50);
      final batch = await store.batch('user-a', 'trip-a');
      await store.append('user-a', 'trip-a', {
        'client_id': 'new-location',
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
        'event': 'location',
      });
      await store.acknowledge('user-a', 'trip-a', batch);
      expect(await store.pending('user-a', 'trip-a'), 1);
      expect(
        (await store.batch('user-a', 'trip-a')).single['client_id'],
        'new-location',
      );
    },
  );
}
