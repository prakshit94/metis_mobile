import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as sqlite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:metis_mobile/features/tracking/tracking_store.dart';
import 'package:metis_mobile/features/tracking/tracking_sync.dart';
import 'package:metis_mobile/services/backend_configuration.dart';
import 'package:metis_mobile/services/api_service.dart';

class UploadCounter extends ApiService {
  int uploads = 0;
  @override
  Future<void> uploadLocations(
    String tripId,
    List<Map<String, dynamic>> samples, {
    String? owner,
  }) async {
    uploads++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('identical user and trip IDs stay isolated; original outbox survives server changes', () async {
    sqfliteFfiInit();
    sqlite.databaseFactory = databaseFactoryFfi;
    final directory = await Directory.systemTemp.createTemp('metis-tenants-');
    await sqlite.databaseFactory.setDatabasesPath(directory.path);
    SharedPreferences.setMockInitialValues({});
    await BackendConfiguration.load();
    final original = BackendConfiguration.current;
    final oldStore = TrackingStore();
    final api = UploadCounter();
    final sync = TrackingSync(oldStore, api);
    TrackingStore? newStore;
    try {
      await oldStore.start('1', '1');
      await oldStore.append('1', '1', {
        'client_id': 'old-server-point',
        'event': 'location',
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      });
      await BackendConfiguration.select('another.example.com');
      newStore = TrackingStore();
      expect(await newStore.journeys('1'), isEmpty);
      expect(await newStore.localLogCount('1', '1'), 0);
      await newStore.start('1', '1');
      await newStore.append('1', '1', {
        'client_id': 'new-server-point',
        'event': 'location',
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      });
      await sync.flush('1');
      expect(api.uploads, 0);
      expect(await oldStore.pending('1', '1'), 1);
      expect(
        (await newStore.batch('1', '1')).single['client_id'],
        'new-server-point',
      );
      await BackendConfiguration.select(original);
      expect(
        (await oldStore.batch('1', '1')).single['client_id'],
        'old-server-point',
      );
    } finally {
      await oldStore.close();
      await newStore?.close();
      await directory.delete(recursive: true);
    }
  });
}
