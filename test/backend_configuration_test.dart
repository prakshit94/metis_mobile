import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/services/backend_configuration.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/screens/login_screen.dart';

class ServerAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Completer<void>? waiting;
  int status = 200;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    await waiting?.future;
    return ResponseBody.fromString(
      jsonEncode({
        'token': 'returned-token',
        'user': {'id': 1},
      }),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await BackendConfiguration.load();
  });

  test('normalizes domains, ports, API paths, local IPs and IPv6', () {
    for (final entry in {
      'example.com': 'https://example.com/api',
      ' test.com/ ': 'https://test.com/api',
      'EXAMPLE.com:8443/api/': 'https://example.com:8443/api',
      '127.0.0.1:8000': 'http://127.0.0.1:8000/api',
      '192.168.1.20:8000/api': 'http://192.168.1.20:8000/api',
      'localhost:8000': 'http://localhost:8000/api',
      'https://example.com/metis/api/': 'https://example.com/metis/api',
      'http://example.com': 'http://example.com/api',
      '[::1]:8000': 'http://[::1]:8000/api',
    }.entries) {
      expect(BackendConfiguration.normalize(entry.key), entry.value);
    }
  });
  test('rejects unsupported addresses before credentials are sent', () {
    for (final value in [
      '',
      'not a host',
      'ftp://example.com',
      'https://name:password@example.com',
      'https://example.com?token=a',
      'https://example.com/#abc',
      'https://',
      'example.com:99999',
    ]) {
      expect(
        () => BackendConfiguration.normalize(value),
        throwsFormatException,
        reason: value,
      );
    }
  });
  test(
    'server persists; switching clears only credentials and remembered email',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', 'old-token');
      await prefs.setString('session_user_id', '1');
      await prefs.setString('remembered_email', 'old@example.com');
      await prefs.setString('tracking_device_id', 'same-device');
      final legacy = BackendConfiguration.current;
      expect(await BackendConfiguration.select('example.com'), isTrue);
      await BackendConfiguration.load();
      expect(BackendConfiguration.current, 'https://example.com/api');
      expect(prefs.getString('auth_token'), isNull);
      expect(prefs.getString('session_user_id'), isNull);
      expect(prefs.getString('remembered_email'), isNull);
      expect(prefs.getString('tracking_device_id'), 'same-device');
      expect(BackendConfiguration.trackingDatabase(legacy), 'trip_tracking.db');
      expect(
        BackendConfiguration.trackingDatabase(BackendConfiguration.current),
        isNot(BackendConfiguration.trackingDatabase(legacy)),
      );
      await prefs.setString('auth_token', 'new-token');
      expect(
        await BackendConfiguration.select('https://example.com/api/'),
        isFalse,
      );
      expect(prefs.getString('auth_token'), 'new-token');
    },
  );
  test('existing API instances use selected backend without forwarding old credentials', () async {
    final adapter = ServerAdapter();
    final api = ApiService(
      client: Dio()..httpClientAdapter = adapter,
      useConfiguredBackend: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', 'old-token');
    await BackendConfiguration.select('test.com');
    await api.login('test@example.com', 'password');
    expect(
      adapter.requests.single.uri.toString(),
      'https://test.com/api/auth/login',
    );
    expect(adapter.requests.single.headers['Authorization'], isNull);
    expect(prefs.getString('auth_token'), 'returned-token');
  });
  test(
    'late login from a previous backend cannot replace new credentials',
    () async {
      final adapter = ServerAdapter()..waiting = Completer<void>();
      final api = ApiService(
        client: Dio()..httpClientAdapter = adapter,
        useConfiguredBackend: true,
      );
      final pending = api.login('a@example.com', 'password');
      final result = expectLater(pending, throwsA(isA<DioException>()));
      while (adapter.requests.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      await BackendConfiguration.select('new.example.com');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', 'new-server-token');
      adapter.waiting!.complete();
      await result;
      expect(prefs.getString('auth_token'), 'new-server-token');
    },
  );
  test(
    'late unauthorized response cannot expire the new server session',
    () async {
      final adapter = ServerAdapter()
        ..waiting = Completer<void>()
        ..status = 401;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', 'same-token');
      final api = ApiService(
        client: Dio()..httpClientAdapter = adapter,
        useConfiguredBackend: true,
      );
      final result = expectLater(
        api.getProfile(),
        throwsA(isA<DioException>()),
      );
      while (adapter.requests.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      await BackendConfiguration.select('new.example.com');
      await prefs.setString('auth_token', 'same-token');
      adapter.waiting!.complete();
      await result;
      expect(prefs.getString('auth_token'), 'same-token');
    },
  );
  test(
    'tracking uploads bound to another server never reach transport',
    () async {
      final adapter = ServerAdapter();
      final api = ApiService(
        client: Dio()..httpClientAdapter = adapter,
        useConfiguredBackend: true,
      )..trackingBackend = BackendConfiguration.current;
      await BackendConfiguration.select('new.example.com');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', 'new-token');
      await prefs.setString('session_user_id', '1');
      await expectLater(
        api.uploadLocations('1', [], owner: '1'),
        throwsA(isA<DioException>()),
      );
      expect(adapter.requests, isEmpty);
    },
  );
  testWidgets(
    'login includes server address and rejects invalid input inline on mobile',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = AuthProvider();
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: const MaterialApp(home: LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Server address'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'ftp://example.com');
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use a server domain'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'saved server stays hidden and can be edited, saved or cancelled',
    (tester) async {
      final auth = AuthProvider();
      addTearDown(auth.dispose);
      Widget login() => ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      );
      await tester.pumpWidget(login());
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'example.com');
      await tester.tap(find.text('Save server'));
      await tester.pumpAndSettle();
      expect(find.text('Server address'), findsNothing);
      expect(find.text('Server configured'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getString(
          BackendConfiguration.preferenceKey,
        ),
        'https://example.com/api',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(login());
      await tester.pumpAndSettle();
      expect(find.text('Server address'), findsNothing);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Server address'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'test.com');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(BackendConfiguration.current, 'https://example.com/api');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'test.com');
      await tester.tap(find.text('Save server'));
      await tester.pumpAndSettle();
      expect(find.text('Server address'), findsNothing);
      expect(BackendConfiguration.current, 'https://test.com/api');
      expect(tester.takeException(), isNull);
    },
  );
}
