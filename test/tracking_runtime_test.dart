import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:metis_mobile/features/tracking/tracking_runtime.dart';
import 'package:metis_mobile/features/tracking/tracking_store.dart';
import 'package:metis_mobile/features/tracking/tracking_sync.dart';
import 'package:metis_mobile/services/api_service.dart';

class RuntimeApi extends ApiService {
  bool offline = true;
  Completer<void>? blocked;
  int uploads = 0;
  int ends = 0;
  @override
  Future<void> uploadLocations(
    String id,
    List<Map<String, dynamic>> samples, {
    String? owner,
  }) async {
    uploads++;
    if (blocked != null) await blocked!.future;
    if (offline) throw StateError('offline');
  }

  @override
  Future<void> tripAction(
    String id,
    String action,
    Map<String, dynamic> data, {
    String? owner,
  }) async {
    if (offline) throw StateError('offline');
    if (action == 'end') ends++;
  }
}

Future<void> until(Future<bool> Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('Condition was not reached');
}

void main() {
  late Directory directory;
  late TrackingStore store;
  late RuntimeApi api;
  late TrackingRuntime runtime;
  late List<StreamController<Map<String, dynamic>>> positions;
  late List<StreamController<Map<String, dynamic>>> gps;
  String? owner;
  var stops = 0;

  TrackingRuntime runner() => TrackingRuntime(
    store: store,
    sync: TrackingSync(store, api),
    currentOwner: () async => owner,
    locations: () {
      final stream = StreamController<Map<String, dynamic>>.broadcast();
      positions.add(stream);
      return stream.stream;
    },
    gpsEvents: () {
      final stream = StreamController<Map<String, dynamic>>.broadcast();
      gps.add(stream);
      return stream.stream;
    },
    telemetry: () async => {},
    onStatus: (_, _) async {},
    onStop: () async => stops++,
    onError: (_) {},
  );
  Map<String, dynamic> location(String id) => {
    'client_id': id,
    'recorded_at': DateTime.now().toUtc().toIso8601String(),
    'event': 'location',
    'latitude': 18.5,
    'longitude': 73.8,
  };

  setUpAll(() {
    sqfliteFfiInit();
    sqlite.databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('tracking-runtime-');
    store = TrackingStore(databasePath: '${directory.path}/tracking.db');
    await store.start(
      'employee',
      '17',
      startedAt: DateTime.now().subtract(const Duration(minutes: 1)),
    );
    api = RuntimeApi();
    positions = [];
    gps = [];
    owner = 'employee';
    stops = 0;
    runtime = runner();
  });
  tearDown(() async {
    api.blocked?.complete();
    await runtime.dispose();
    // Wait for an already started pass before closing its database.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    for (final controller in [...positions, ...gps]) {
      await controller.close();
    }
    await store.close();
    await directory.delete(recursive: true);
  });

  test(
    'slow upload and repeated refresh never cancel healthy GPS capture',
    () async {
      api.offline = false;
      api.blocked = Completer<void>();
      await runtime.tick();
      await until(() async => api.uploads > 0);
      final original = positions.single;
      original.add(location('during-upload'));
      await until(
        () async =>
            (await store.journeys('employee')).single['last_location'] != null,
      );
      for (var i = 0; i < 3; i++) {
        await runtime.tick(heartbeat: false);
      }
      expect(positions.length, 1);
      expect(original.hasListener, isTrue);
      expect(stops, 0);
      expect((await store.journeys('employee')).single['capturing'], 1);
      api.blocked!.complete();
      api.blocked = null;
      await runtime.syncPending('employee');
      expect(await store.pending('employee', '17'), 0);
      expect(api.ends, 0);
    },
  );

  test(
    'closed and failed GPS streams restart without ending the trip',
    () async {
      await runtime.tick();
      await runtime.syncPending('employee');
      await positions.single.close();
      await until(
        () async => (await store.journeys('employee')).single['error'] != null,
      );
      await runtime.tick(heartbeat: false);
      expect(positions.length, 2);
      positions.last.addError(StateError('GPS disabled'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await runtime.tick(heartbeat: false);
      expect(positions.length, 3);
      positions.last.add(location('recovered'));
      await until(
        () async =>
            (await store.journeys('employee')).single['last_location'] != null,
      );
      expect((await store.journeys('employee')).single['capturing'], 1);
      expect(api.ends, 0);
    },
  );

  test('service recreation recovers persisted trip and unsynced samples without UI', () async {
    await runtime.tick();
    await runtime.syncPending('employee');
    positions.single.add(location('before-close'));
    await until(
      () async =>
          (await store.journeys('employee')).single['last_location'] != null,
    );
    await runtime.dispose();
    await store.close();
    store = TrackingStore(databasePath: '${directory.path}/tracking.db');
    runtime = runner();
    await runtime.tick();
    await runtime.syncPending('employee');
    expect(positions.length, 2);
    expect(await store.pending('employee', '17'), greaterThanOrEqualTo(3));
    expect((await store.journeys('employee')).single['capturing'], 1);
    expect(api.ends, 0);
    expect(stops, 0);
  });

  test('explicit offline end cancels capture during blocked upload and ends only after acknowledgement', () async {
    api.offline = false;
    api.blocked = Completer<void>();
    await runtime.tick();
    await until(() async => api.uploads > 0);
    final source = positions.single;
    await store.end('employee', '17', {});
    final before = await store.pending('employee', '17');
    await runtime.tick(heartbeat: false);
    expect(source.hasListener, isFalse);
    source.add(location('after-end'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await store.pending('employee', '17'), before);
    expect(api.ends, 0);
    api.blocked!.complete();
    api.blocked = null;
    await runtime.syncPending('employee');
    await runtime.tick(heartbeat: false);
    await runtime.syncPending('employee');
    await until(() async => (await store.journeys('employee')).isEmpty);
    expect(api.ends, 1);
  });

  test('session loss pauses service but preserves trip, evidence and ending intent', () async {
    await runtime.tick();
    await runtime.syncPending('employee');
    final pending = await store.pending('employee', '17');
    owner = null;
    await runtime.tick();
    expect(positions.single.hasListener, isFalse);
    expect(stops, 1);
    expect((await store.journeys('employee')).single['capturing'], 1);
    expect(await store.pending('employee', '17'), pending);
    expect(api.ends, 0);
  });

  test(
    'old-account location callbacks never write into a new account trip',
    () async {
      await runtime.tick();
      await runtime.syncPending('employee');
      final previous = positions.single;
      await store.start('another', '29');
      owner = 'another';
      await runtime.tick();
      await runtime.syncPending('another');
      previous.add(location('wrong-owner'));
      positions.last.add(location('right-owner'));
      await until(
        () async =>
            (await store.journeys('another')).single['last_location'] != null,
      );
      final logs = await store.localLogs('employee', '17');
      expect(logs.any((log) => log['client_id'] == 'wrong-owner'), isFalse);
      expect(api.ends, 0);
    },
  );

  test('limited background fetch sync leaves further batches and active trip intact', () async {
    api.offline = false;
    for (var i = 0; i < 123; i++) {
      await store.append('employee', '17', location('point-$i'));
    }
    await TrackingSync(store, api).flush('employee', maxBatchesPerJourney: 1);
    expect(api.uploads, 1);
    expect(await store.pending('employee', '17'), 73);
    expect((await store.journeys('employee')).single['capturing'], 1);
    expect(api.ends, 0);
  });
}
