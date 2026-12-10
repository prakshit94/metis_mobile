import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/providers/cart_provider.dart';
import 'package:metis_mobile/services/api_service.dart';

class IdentityApi extends ApiService {
  bool fail = false;
  @override
  Future<Map<String, dynamic>> getProfile() async {
    if (fail) throw StateError('expired');
    return {
      'user': {'id': 42, 'name': 'Field user'},
      'permissions': ['trips-use'],
    };
  }

  @override
  Future<void> logout() async {}
}

class CapabilityApi extends ApiService {
  @override
  Future<Map<String, dynamic>> getProfile() async => {
    'user': {'id': 43},
    'permissions': ['analytics-view'],
    'capabilities': {
      'analytics-view': false,
      'trips-review-direct-reports': true,
    },
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'restored session loads identity and effective grants; logout clears them',
    () async {
      SharedPreferences.setMockInitialValues({'auth_token': 'test-only'});
      final auth = AuthProvider(apiService: IdentityApi());
      await auth.restoreSession();
      expect(auth.isInitializing, false);
      expect(auth.isAuthenticated, true);
      expect(auth.user?['id'], 42);
      expect(auth.can('trips-use'), true);
      expect(auth.can('trips-view-team'), false);
      await auth.logout();
      expect(auth.user, null);
      expect(auth.can('trips-use'), false);
    },
  );
  test('invalid restored identity never opens protected app', () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'test-only'});
    final auth = AuthProvider(apiService: IdentityApi()..fail = true);
    await auth.restoreSession();
    expect(auth.isAuthenticated, false);
    expect(auth.isInitializing, false);
  });
  test('changing account clears selected customer', () {
    final cart = CartProvider()..setSession('first');
    cart.setCustomer({'id': 1});
    cart.setSession('second');
    expect(cart.selectedCustomer, null);
    expect(cart.itemCount, 0);
  });
  test('effective backend gates control native workspace visibility', () async {
    SharedPreferences.setMockInitialValues({'auth_token': 'test-only'});
    final auth = AuthProvider(apiService: CapabilityApi());
    await auth.restoreSession();
    expect(auth.can('analytics-view'), false);
    expect(auth.can('trips-review-direct-reports'), true);
    auth.dispose();
  });
}
