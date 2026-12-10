import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/services/api_service.dart';

class ChallengeApi extends ApiService {
  int identities = 0;
  @override
  Future<Map<String, dynamic>> login(String email, String password) async => {
    'two_factor_required': true,
    'challenge_token': 'test-challenge',
    'method': 'authenticator',
  };
  @override
  Future<Map<String, dynamic>> getProfile() async {
    identities++;
    return {
      'user': {'id': 42},
      'permissions': ['trips-use'],
    };
  }

  @override
  Future<Map<String, dynamic>> twoFactor(
    String action,
    String challenge, {
    String? code,
    String? method,
  }) async {
    if (action == 'challenge' && code != '123456') {
      throw StateError('invalid code');
    }
    return {
      'token': 'test-only',
      'recovery_codes': ['one-use-code'],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'password challenge cannot authenticate or load grants before verification',
    () async {
      final api = ChallengeApi();
      final auth = AuthProvider(apiService: api);
      expect(await auth.login('test@example.invalid', 'password'), false);
      expect(auth.requiresTwoFactor, true);
      expect(auth.isAuthenticated, false);
      expect(api.identities, 0);
      await expectLater(auth.verifyTwoFactor('wrong'), throwsStateError);
      expect(auth.isAuthenticated, false);
      expect(auth.requiresTwoFactor, true);
      expect(await auth.verifyTwoFactor('123456'), ['one-use-code']);
      expect(auth.isAuthenticated, true);
      expect(auth.requiresTwoFactor, false);
      expect(auth.can('trips-use'), true);
      expect(api.identities, 1);
      auth.dispose();
    },
  );
  test('cancel drops the in-memory challenge', () async {
    final auth = AuthProvider(apiService: ChallengeApi());
    await auth.login('test@example.invalid', 'password');
    auth.cancelChallenge();
    expect(auth.requiresTwoFactor, false);
    expect(auth.isAuthenticated, false);
    auth.dispose();
  });
}
