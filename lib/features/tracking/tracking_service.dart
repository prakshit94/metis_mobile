import '../../services/backend_configuration.dart';

import 'dart:async';
import 'dart:ui';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../services/api_service.dart';
import 'tracking_store.dart';
import 'tracking_sync.dart';
import 'tracking_runtime.dart';

bool get trackingSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

class TripTracking {
  static bool _configured = false;
  static Future<void>? _configuration;
  static Future<void> configure() async {
    if (!trackingSupported || _configured) return;
    final existing = _configuration;
    if (existing != null) return existing;
    final pending = _configureService();
    _configuration = pending;
    try {
      await pending;
    } finally {
      _configuration = null;
    }
  }

  static Future<void> _configureService() async {
    final ready = await FlutterBackgroundService().configure(
      androidConfiguration: AndroidConfiguration(
        onStart: trackingEntry,
        autoStart: false,
        autoStartOnBoot:
            await Geolocator.checkPermission() == LocationPermission.always,
        isForegroundMode: true,
        foregroundServiceTypes: [AndroidForegroundType.location],
        initialNotificationTitle: 'Metis trip tracking',
        initialNotificationContent: 'Saving trip locations on this device',
        foregroundServiceNotificationId: 7401,
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: trackingEntry,
        onBackground: trackingBackgroundFetch,
      ),
    );
    if (!ready) {
      throw StateError(
        'Background recording could not be configured. Retry after checking app settings.',
      );
    }
    FlutterBackgroundService()
        .on('sessionExpired')
        .listen((_) => ApiService.sessionExpired.value++);
    _configured = true;
  }

  static Future<void> requirePermission() async {
    if (!trackingSupported) {
      throw StateError('Background trip tracking requires Android or iOS.');
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Enable location services before starting your trip.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.whileInUse) {
      // Separate foreground and background permission requests, as required by Android.
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location permission is required. Enable it in device settings.',
      );
    }
    if (permission != LocationPermission.always) {
      throw StateError(
        'Allow location access all the time in app settings before starting background trip recording.',
      );
    }
  }

  static Future<void> start(
    String owner,
    String trip, {
    DateTime? startedAt,
  }) async {
    // Persist the server-created trip before any service/permission operation
    // that can fail. App restart can then recover the same trip.
    await TrackingStore().start(owner, trip, startedAt: startedAt);
    await requirePermission();
    await resume();
  }

  static Future<void> resume() async {
    if (!trackingSupported) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final owner = prefs.getString('session_user_id');
    await TrackingStore().pruneAcknowledged();
    if (owner == null || (await TrackingStore().journeys(owner)).isEmpty) {
      return;
    }
    await configure();
    if (!await FlutterBackgroundService().isRunning()) {
      if (!await FlutterBackgroundService().startService()) {
        throw StateError(
          'Background recording could not start. Reopen the trip and retry.',
        );
      }
    }
    FlutterBackgroundService().invoke('refresh');
  }

  static Future<void> end(
    String owner,
    String trip,
    Map<String, dynamic> data,
  ) async {
    await TrackingStore().end(owner, trip, data);
    await resume();
    FlutterBackgroundService().invoke('refresh');
  }

  static Future<Map<String, bool>> health() async => {
    'running': await FlutterBackgroundService().isRunning(),
    'gps': await Geolocator.isLocationServiceEnabled(),
    'background':
        await Geolocator.checkPermission() == LocationPermission.always,
  };

  static void sessionChanged() {
    if (trackingSupported) FlutterBackgroundService().invoke('refresh');
  }
}

LocationSettings trackingLocationSettings() => Platform.isAndroid
    ? AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 10),
        maxUpdateAge: Duration.zero,
      )
    : AppleSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 5,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );

Map<String, dynamic> trackingPosition(Position p) => {
  'client_id': const Uuid().v4(),
  'recorded_at': p.timestamp.toUtc().toIso8601String(),
  'latitude': p.latitude,
  'longitude': p.longitude,
  'accuracy_m': p.accuracy,
  'speed_mps': p.speed < 0 ? 0 : p.speed,
  'heading': p.heading < 0 ? 0 : p.heading,
  'altitude_m': p.altitude,
  'event': 'location',
  'gps_enabled': true,
  'is_mock_location': p.isMocked,
};

Future<String?> trackingOwner() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  return prefs.getString('auth_token') == null
      ? null
      : prefs.getString('session_user_id');
}

Future<Map<String, dynamic>> trackingTelemetry() async {
  final telemetry = <String, dynamic>{};
  try {
    final battery = Battery();
    telemetry['battery_percent'] = await battery.batteryLevel;
    final state = await battery.batteryState;
    telemetry['is_charging'] =
        state == BatteryState.charging || state == BatteryState.full;
  } catch (_) {
    /* Unknown telemetry is omitted rather than invented. */
  }
  try {
    final networks = await Connectivity().checkConnectivity();
    telemetry['network_type'] = networks.contains(ConnectivityResult.wifi)
        ? 'wifi'
        : networks.contains(ConnectivityResult.mobile)
        ? 'cellular'
        : networks.contains(ConnectivityResult.ethernet)
        ? 'ethernet'
        : networks.contains(ConnectivityResult.none)
        ? 'none'
        : 'unknown';
  } catch (_) {}
  try {
    telemetry['gps_enabled'] = await Geolocator.isLocationServiceEnabled();
  } catch (_) {}
  final prefs = await SharedPreferences.getInstance();
  var deviceId = prefs.getString('tracking_device_id');
  if (deviceId == null) {
    deviceId = const Uuid().v4();
    await prefs.setString('tracking_device_id', deviceId);
  }
  telemetry['device_id'] = deviceId;
  try {
    final info = await PackageInfo.fromPlatform();
    telemetry['metadata'] = {
      'app_version': info.version,
      'os': defaultTargetPlatform.name,
    };
  } catch (_) {}
  return telemetry;
}

@pragma('vm:entry-point')
void trackingEntry(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await BackendConfiguration.load();
  final store = TrackingStore();
  final sync = TrackingSync(store, ApiService());
  void expired() => service.invoke('sessionExpired');
  ApiService.sessionExpired.addListener(expired);
  Timer? timer;
  StreamSubscription<Map<String, dynamic>?>? refresh;
  late final TrackingRuntime runtime;
  runtime = TrackingRuntime(
    store: store,
    sync: sync,
    currentOwner: () async {
      await BackendConfiguration.load();
      if (store.backend != BackendConfiguration.current) return null;
      return trackingOwner();
    },
    locations: () => Geolocator.getPositionStream(
      locationSettings: trackingLocationSettings(),
    ).map(trackingPosition),
    gpsEvents: () => Geolocator.getServiceStatusStream().map(
      (status) => {
        'client_id': const Uuid().v4(),
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
        'event': 'gps',
        'gps_enabled': status == ServiceStatus.enabled,
      },
    ),
    telemetry: trackingTelemetry,
    onStatus: (trip, pending) async {
      if (service is AndroidServiceInstance) {
        await service.setAutoStartOnBootMode(
          await Geolocator.checkPermission() == LocationPermission.always,
        );
        await service.setForegroundNotificationInfo(
          title: 'Metis trip tracking',
          content: trip == null
              ? 'Uploading saved trip logs'
              : 'Trip $trip • $pending logs waiting to sync',
        );
      }
    },
    onStop: () async {
      timer?.cancel();
      await refresh?.cancel();
      ApiService.sessionExpired.removeListener(expired);
      if (service is AndroidServiceInstance) {
        await service.setAutoStartOnBootMode(false);
      }
      // Service shutdown is never a trip End request. Saved state is retained.
      await service.stopSelf();
    },
    onError: (message) => service.invoke('trackingError', {'message': message}),
  );
  refresh = service.on('refresh').listen((_) {
    // Reconcile capture state without cancelling an unchanged GPS subscription,
    // even if a previous upload is still in flight.
    unawaited(runtime.tick(heartbeat: false));
  });
  timer = Timer.periodic(
    const Duration(seconds: 30),
    (_) => unawaited(runtime.tick()),
  );
  await runtime.tick();
}

/// Opportunistic iOS recovery, not a continuous timer. Core Location handles
/// ongoing background updates; iOS decides when this short callback can run.
@pragma('vm:entry-point')
Future<bool> trackingBackgroundFetch(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await BackendConfiguration.load();
  final store = TrackingStore();
  try {
    return await (() async {
      final owner = await trackingOwner();
      if (owner == null) return false;
      final journeys = await store.journeys(owner);
      final capture = journeys.where((j) => j['capturing'] == 1).firstOrNull;
      if (capture != null &&
          await Geolocator.checkPermission() == LocationPermission.always &&
          await Geolocator.isLocationServiceEnabled()) {
        try {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 5),
            ),
          );
          final started = DateTime.tryParse('${capture['started']}');
          if (started == null || !position.timestamp.isBefore(started)) {
            await store.append(
              owner,
              '${capture['trip']}',
              trackingPosition(position),
            );
          }
        } catch (_) {
          /* Keep the existing outbox if GPS is temporarily unavailable. */
        }
      }
      await TrackingSync(store, ApiService()).flush(
        owner,
        maxBatchesPerJourney: 1,
        timeBudget: const Duration(seconds: 12),
      );
      return true;
    })().timeout(const Duration(seconds: 20));
  } catch (_) {
    return false;
  }
}
