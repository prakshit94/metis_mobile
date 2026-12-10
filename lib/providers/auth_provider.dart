import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../features/tracking/tracking_store.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../services/backend_configuration.dart';
import '../features/tracking/tracking_service.dart';

class AuthProvider with ChangeNotifier {
  final ApiService _apiService;
  AuthProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService() {
    ApiService.sessionExpired.addListener(_expireSession);
  }

  void _expireSession() {
    TripTracking.sessionChanged();
    _isAuthenticated = false;
    _user = null;
    _permissions = {};
    _roles = [];
    _challenge = null;
    notifyListeners();
  }

  @override
  void dispose() {
    ApiService.sessionExpired.removeListener(_expireSession);
    super.dispose();
  }

  Map<String, dynamic>? _challenge;
  Map<String, dynamic>? get challenge => _challenge;
  bool get requiresTwoFactor => _challenge != null;
  void cancelChallenge() {
    _challenge = null;
  }

  Future<Map<String, dynamic>> setupTwoFactor(String method) => _apiService
      .twoFactor('enroll', _challenge!['challenge_token'], method: method);
  Future<void> sendTwoFactorEmail() async {
    await _apiService.twoFactor('email', _challenge!['challenge_token']);
  }

  Future<List<String>> verifyTwoFactor(String code) async {
    final result = await _apiService.twoFactor(
      'challenge',
      _challenge!['challenge_token'],
      code: code,
    );
    await _loadIdentity();
    _challenge = null;
    _isInitializing = false;
    notifyListeners();
    return (result['recovery_codes'] as List? ?? []).map((e) => '$e').toList();
  }

  bool _isInitializing = true;
  Set<String> _permissions = {};
  List<String> _roles = [];
  List<String> get roles => List.unmodifiable(_roles);

  List<String> _profileRoles(Map identity) => (identity['roles'] as List? ?? [])
      .map((role) => role is Map ? '${role['name'] ?? ''}' : '$role')
      .where((role) => role.trim().isNotEmpty)
      .toSet()
      .toList();

  Future<void> refreshProfile() async {
    final previous = _user;
    if (!_isAuthenticated || previous == null) return;
    final identity = await _apiService.getProfile();
    if (!_isAuthenticated || !identical(_user, previous)) return;
    final user = identity['user'];
    if (user is! Map || '${user['id']}' != '${previous['id']}') {
      throw const FormatException('Invalid profile response');
    }
    _user = Map<String, dynamic>.from(user);
    _roles = _profileRoles(identity);
    notifyListeners();
  }

  bool get isInitializing => _isInitializing;
  bool can(String permission) => _permissions.contains(permission);

  Future<void> restoreSession() async {
    try {
      await BackendConfiguration.load();
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('auth_token') != null) await _loadIdentity();
    } catch (_) {
      _isAuthenticated = false;
      _user = null;
      _permissions = {};
      _roles = [];
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> _loadIdentity() async {
    final identity = await _apiService.getProfile();
    if (identity['user'] is! Map) {
      throw const FormatException('Missing identity');
    }
    _user = Map<String, dynamic>.from(identity['user']);
    _roles = _profileRoles(identity);
    _permissions = (identity['permissions'] as List? ?? [])
        .map((e) => e.toString())
        .toSet();
    final capabilities = identity['capabilities'];
    if (capabilities is Map) {
      for (final entry in capabilities.entries) {
        if (entry.value == true) {
          _permissions.add('${entry.key}');
        } else if (entry.value == false) {
          _permissions.remove('${entry.key}');
        }
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('session_user_id', _user!['id'].toString());
    _isAuthenticated = true;
    if (trackingSupported) {
      try {
        await TripTracking.resume();
      } catch (_) {
        /* Resume can require foreground permissions; overview offers retry. */
      }
    }
  }

  bool _isAuthenticated = false;
  Map<String, dynamic>? _user;
  bool _isLoading = false;
  String? loginError;

  bool get isAuthenticated => _isAuthenticated;
  Map<String, dynamic>? get user => _user;
  bool get isLoading => _isLoading;

  Future<void> selectServer(String address) async {
    if (_isLoading) return;
    final next = BackendConfiguration.normalize(address);
    await BackendConfiguration.load();
    if (next != BackendConfiguration.current && trackingSupported) {
      final store = TrackingStore();
      try {
        final db = await store.db;
        final pending = await db.rawQuery('SELECT trip FROM journeys LIMIT 1');
        if (pending.isNotEmpty) {
          throw StateError(
            'End your current trip and sync its saved logs before changing servers.',
          );
        }
      } finally {
        await store.close();
      }
    }
    if (await BackendConfiguration.select(address)) _expireSession();
  }

  Future<bool> login(String email, String password) async {
    if (_isLoading) return false;
    _challenge = null;
    loginError = null;
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _apiService.login(email, password);
      if (response['two_factor_required'] == true) {
        if (response['challenge_token'] is! String) {
          throw const FormatException('Invalid challenge');
        }
        _challenge = response;
        _isLoading = false;
        notifyListeners();
        return false;
      }
      final candidate =
          response['user'] ??
          (response['data'] is Map ? response['data']['user'] : null);
      if (candidate is! Map) {
        throw const FormatException(
          'Login response did not include user details',
        );
      }
      _isAuthenticated = true;
      _user = Map<String, dynamic>.from(candidate);
      await _loadIdentity();
      _isInitializing = false;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      loginError = e is DioException && e.response == null
          ? 'Cannot connect to this server. Check the address and your connection.'
          : e is DioException && e.response?.statusCode == 404
          ? 'The server API was not found. Check the server address.'
          : 'Sign-in failed. Check your credentials and server address.';
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      _permissions = {};
      _roles = [];
      _isAuthenticated = false;
      _user = null;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _apiService.logout();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('session_user_id');
    TripTracking.sessionChanged();
    _isAuthenticated = false;
    _user = null;
    _permissions = {};
    _roles = [];
    _challenge = null;
    notifyListeners();
  }
}
