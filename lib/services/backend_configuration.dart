import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// One selected infrastructure per installation; credentials never follow a change.
class BackendConfiguration {
  static const preferenceKey = 'backend_api_url';
  static const legacyTrackingKey = 'legacy_tracking_backend';
  static const buildUrl = String.fromEnvironment('METIS_API_BASE_URL');
  static String get defaultUrl => buildUrl.isNotEmpty
      ? normalize(buildUrl)
      : defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8000/api'
      : 'http://127.0.0.1:8000/api';
  static String? _current;
  static String get current => _current ?? defaultUrl;
  static String? legacyTrackingBackend;

  static String normalize(String input) {
    var value = input.trim();
    if (value.isEmpty || RegExp(r'\s').hasMatch(value)) {
      throw const FormatException('Enter a valid server address.');
    }
    if (!value.contains('://')) {
      final host = value.split('/').first.split(':').first.toLowerCase();
      final local =
          host == 'localhost' ||
          host.endsWith('.local') ||
          RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) ||
          value.startsWith('[');
      value = '${local ? 'http' : 'https'}://$value';
    }
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535 ||
        uri.pathSegments.any((part) => part == '..' || part == '.')) {
      throw const FormatException(
        'Use a server domain or HTTP/HTTPS address without a query or password.',
      );
    }
    var path = uri.path.replaceAll(RegExp(r'/+$'), '');
    if (!path.endsWith('/api')) path = '$path/api';
    return uri.replace(host: uri.host.toLowerCase(), path: path).toString();
  }

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    _current = normalize(prefs.getString(preferenceKey) ?? defaultUrl);
    legacyTrackingBackend = prefs.getString(legacyTrackingKey);
    if (legacyTrackingBackend == null) {
      legacyTrackingBackend = current;
      await prefs.setString(legacyTrackingKey, current);
    }
  }

  static Future<bool> select(String input) async {
    final next = normalize(input);
    await load();
    final prefs = await SharedPreferences.getInstance();
    if (next == current) {
      await prefs.setString(preferenceKey, next);
      return false;
    }
    // Remove credentials before making the new address visible to any isolate.
    await prefs.remove('auth_token');
    await prefs.remove('session_user_id');
    await prefs.remove('remembered_email');
    await prefs.setString(preferenceKey, next);
    _current = next;
    return true;
  }

  static String trackingDatabase(String server) =>
      server == legacyTrackingBackend
      ? 'trip_tracking.db'
      : 'trip_tracking_${const Uuid().v5(Namespace.url.value, server)}.db';
}
