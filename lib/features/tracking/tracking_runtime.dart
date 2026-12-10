import 'dart:async';

import 'package:uuid/uuid.dart';

import 'tracking_store.dart';
import 'tracking_sync.dart';

/// Owns capture separately from network work. UI/service restarts never end trips.
/// Sources are injected so restart, GPS failures and slow uploads are testable.
class TrackingRuntime {
  TrackingRuntime({
    required this.store,
    required this.sync,
    required this.currentOwner,
    required this.locations,
    required this.gpsEvents,
    required this.telemetry,
    required this.onStatus,
    required this.onStop,
    required this.onError,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final TrackingStore store;
  final TrackingSync sync;
  final Future<String?> Function() currentOwner;
  final Stream<Map<String, dynamic>> Function() locations;
  final Stream<Map<String, dynamic>> Function() gpsEvents;
  final Future<Map<String, dynamic>> Function() telemetry;
  final Future<void> Function(String? trip, int pending) onStatus;
  final Future<void> Function() onStop;
  final void Function(String message) onError;
  final DateTime Function() now;
  StreamSubscription<Map<String, dynamic>>? _positions;
  StreamSubscription<Map<String, dynamic>>? _gps;
  String? _owner;
  String? _trip;
  DateTime? _startedAt;
  int _captureGeneration = 0;
  int _positionGeneration = 0;
  int _gpsGeneration = 0;
  bool _disposed = false;
  bool _monitoring = false;
  bool _refreshAgain = false;
  Future<void>? _upload;

  Map<String, dynamic> event(String kind) => {
    'client_id': const Uuid().v4(),
    'recorded_at': now().toUtc().toIso8601String(),
    'event': kind,
  };

  Future<void> _report(String owner, String trip, String message) async {
    try {
      await store.failure(owner, trip, message);
    } catch (_) {
      onError('Device storage cannot save trip locations.');
    }
  }

  Future<void> _cancelCapture() async {
    _captureGeneration++;
    _positionGeneration++;
    _gpsGeneration++;
    final positions = _positions;
    final gps = _gps;
    _positions = null;
    _gps = null;
    await positions?.cancel();
    await gps?.cancel();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _cancelCapture();
  }

  Future<void> _stop() async {
    await dispose();
    await onStop();
  }

  bool _matches(String owner, String trip, int generation) =>
      !_disposed &&
      _owner == owner &&
      _trip == trip &&
      generation == _captureGeneration;

  Future<void> _record(
    String owner,
    String trip,
    int generation,
    Map<String, dynamic> sample,
  ) async {
    if (!_matches(owner, trip, generation)) return;
    final at = DateTime.tryParse('${sample['recorded_at']}');
    if (at == null || (_startedAt != null && at.isBefore(_startedAt!))) return;
    try {
      // append checks capturing inside the same transaction as the write, so
      // an in-flight callback cannot add records after the explicit End action.
      await store.append(owner, trip, sample);
      if (_matches(owner, trip, generation) &&
          await store.pending(owner, trip) >= 50) {
        unawaited(syncPending(owner));
      }
    } catch (_) {
      await _report(
        owner,
        trip,
        'Could not save location. Check device storage and permissions.',
      );
    }
  }

  Future<void> _positionFailed(
    String owner,
    String trip,
    int capture,
    int stream,
  ) async {
    if (!_matches(owner, trip, capture) || stream != _positionGeneration) {
      return;
    }
    final old = _positions;
    _positions = null;
    _positionGeneration++;
    try {
      await old?.cancel();
    } catch (_) {}
    await _report(
      owner,
      trip,
      'Location interrupted. Retrying automatically; check GPS and location permissions.',
    );
  }

  Future<void> _gpsFailed(
    String owner,
    String trip,
    int capture,
    int stream,
  ) async {
    if (!_matches(owner, trip, capture) || stream != _gpsGeneration) return;
    final old = _gps;
    _gps = null;
    _gpsGeneration++;
    try {
      await old?.cancel();
    } catch (_) {}
  }

  Future<void> _ensureCapture(String owner, String trip) async {
    final capture = _captureGeneration;
    if (_positions == null) {
      final stream = ++_positionGeneration;
      try {
        _positions = locations().listen(
          (sample) => unawaited(_record(owner, trip, capture, sample)),
          onError: (Object error) =>
              unawaited(_positionFailed(owner, trip, capture, stream)),
          onDone: () =>
              unawaited(_positionFailed(owner, trip, capture, stream)),
          cancelOnError: false,
        );
        await store.append(owner, trip, event('resume'));
      } catch (_) {
        await _positionFailed(owner, trip, capture, stream);
      }
    }
    if (_gps == null) {
      final stream = ++_gpsGeneration;
      try {
        _gps = gpsEvents().listen(
          (sample) {
            unawaited(_record(owner, trip, capture, sample));
            if (sample['gps_enabled'] == true) {
              unawaited(tick(heartbeat: false));
            }
          },
          onError: (Object error) =>
              unawaited(_gpsFailed(owner, trip, capture, stream)),
          onDone: () => unawaited(_gpsFailed(owner, trip, capture, stream)),
        );
      } catch (_) {
        await _gpsFailed(owner, trip, capture, stream);
      }
    }
  }

  /// Coalesces refreshes, but never waits for HTTP before repairing GPS capture.
  Future<void> tick({bool heartbeat = true}) async {
    if (_disposed) return;
    if (_monitoring) {
      _refreshAgain = true;
      return;
    }
    _monitoring = true;
    try {
      final owner = await currentOwner();
      if (_disposed) return;
      if (owner == null) {
        await _stop();
        return;
      }
      final journeys = await store.journeys(owner);
      final capturing = journeys.where((j) => j['capturing'] == 1).firstOrNull;
      final trip = capturing?['trip'] as String?;
      if (_owner != owner || _trip != trip) {
        await _cancelCapture();
        _owner = owner;
        _trip = trip;
        _startedAt = DateTime.tryParse('${capturing?['started']}');
      }
      if (_disposed) return;
      if (trip != null) {
        await _ensureCapture(owner, trip);
        if (heartbeat) {
          Map<String, dynamic> details = {};
          try {
            details = await telemetry().timeout(const Duration(seconds: 5));
          } catch (_) {}
          await _record(owner, trip, _captureGeneration, {
            ...details,
            ...event('heartbeat'),
          });
        }
      }
      await onStatus(trip, trip == null ? 0 : await store.pending(owner, trip));
      if (journeys.isEmpty) {
        await _stop();
        return;
      }
      unawaited(syncPending(owner));
    } catch (_) {
      if (_owner != null && _trip != null) {
        await _report(
          _owner!,
          _trip!,
          'Tracking recovery pending. Check location permissions and device storage.',
        );
      }
    } finally {
      _monitoring = false;
      if (_refreshAgain && !_disposed) {
        _refreshAgain = false;
        unawaited(tick(heartbeat: false));
      }
    }
  }

  Future<void> syncPending(String owner) {
    if (_disposed) return Future.value();
    return _upload ??= _flush(owner).whenComplete(() => _upload = null);
  }

  Future<void> _flush(String owner) async {
    try {
      await sync.flush(owner);
      if (_disposed || _owner != owner) return;
      // Finishing a confirmed End may remove the last journey. Active journeys
      // remain persisted even after every sample has been acknowledged.
      if ((await store.journeys(owner)).isEmpty) await tick(heartbeat: false);
    } catch (_) {
      if (!_disposed) onError('Saved trip logs are waiting to sync.');
    }
  }
}
