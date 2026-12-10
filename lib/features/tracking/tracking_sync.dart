import 'dart:convert';

import '../../services/backend_configuration.dart';

import '../../services/api_service.dart';
import 'tracking_store.dart';

class TrackingSync {
  TrackingSync(this.store, this.api) {
    if (store.databasePath == null) api.trackingBackend = store.backend;
  }
  final TrackingStore store;
  final ApiService api;
  bool _syncing = false;
  Future<void> flush(
    String owner, {
    int maxBatchesPerJourney = 20,
    Duration? timeBudget,
  }) async {
    if (store.databasePath == null) {
      await BackendConfiguration.load();
      if (store.backend != BackendConfiguration.current) return;
    }
    final elapsed = Stopwatch()..start();
    if (_syncing) return;
    _syncing = true;
    try {
      await store.pruneAcknowledged();
      for (final journey in await store.journeys(owner)) {
        if (timeBudget != null && elapsed.elapsed >= timeBudget) break;
        final trip = journey['trip'] as String;
        try {
          // Bound work per pass; retry remaining batches on the next tick.
          for (var n = 0; n < maxBatchesPerJourney; n++) {
            if (timeBudget != null && elapsed.elapsed >= timeBudget) break;
            final batch = await store.batch(owner, trip);
            if (batch.isEmpty) break;
            if (store.databasePath == null &&
                store.backend != BackendConfiguration.current) {
              return;
            }
            await api.uploadLocations(trip, batch, owner: owner);
            await store.acknowledge(owner, trip, batch);
          }
          if (timeBudget != null && elapsed.elapsed >= timeBudget) break;
          if (journey['ending'] != null &&
              await store.pending(owner, trip) == 0) {
            await api.tripAction(
              trip,
              'end',
              Map<String, dynamic>.from(
                jsonDecode(journey['ending'] as String),
              ),
              owner: owner,
            );
            await store.finish(owner, trip);
          } else {
            await store.syncFailure(owner, trip, null);
          }
        } catch (_) {
          await store.syncFailure(
            owner,
            trip,
            'Sync pending. Retained locally; retrying automatically.',
          );
        }
      }
    } finally {
      _syncing = false;
    }
  }
}
