import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/features/tracking/tracking_screen.dart';
import 'package:metis_mobile/features/tracking/start_trip_screen.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/theme/app_theme.dart';

import 'field_operations_test.dart' show TripsApi, trip;

class FieldAuth extends AuthProvider {
  @override
  bool can(String permission) => permission == 'trips-use';
  @override
  Map<String, dynamic>? get user => {'id': 7};
}

class ActiveTripApi extends TripsApi {
  String? activeId = '17';
  bool activeFails = false;
  int checks = 0;
  int ended = 0;
  Completer<String?>? pendingCheck;
  @override
  Future<String?> getActiveTripId() async {
    checks++;
    if (activeFails) throw StateError('offline');
    return pendingCheck == null ? activeId : pendingCheck!.future;
  }

  @override
  Future<Map<String, dynamic>> getTrip(String id) async => {
    'data': {
      ...trip,
      'id': int.parse(id),
      'user_id': 7,
      'approval_status': 'draft',
      'status': ended == 0 ? 'active' : 'completed',
    },
    'summary': <String, dynamic>{},
  };
  @override
  Future<void> tripAction(
    String id,
    String action,
    Map<String, dynamic> data, {
    String? owner,
  }) async {
    if (action == 'end') {
      ended++;
      activeId = null;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getTripOptions() async => [
    {'id': 1, 'kind': 'purpose', 'name': 'Customer visit'},
    {'id': 2, 'kind': 'vehicle', 'name': 'Car'},
  ];
}

Future<void> mount(WidgetTester tester, ActiveTripApi api) async {
  final auth = FieldAuth();
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: TrackingScreen(apiService: api),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'running trip stays visible outside register filters and ends through existing confirmation',
    (tester) async {
      final api = ActiveTripApi();
      await mount(tester, api);
      expect(find.text('Start trip'), findsNothing);
      expect(find.text('End trip'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(find.text('End trip'), findsOneWidget);
      await tester.tap(find.text('End trip'));
      await tester.pumpAndSettle();
      expect(api.checks, greaterThanOrEqualTo(3));
      expect(find.text('Closing odometer (km)'), findsOneWidget);
      expect(find.byType(StartTripScreen), findsNothing);
      expect(api.ended, 0);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm end'), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(api.ended, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Start trip'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'unknown or failed active status does not expose Start trip and retry recovers',
    (tester) async {
      final api = ActiveTripApi()..pendingCheck = Completer<String?>();
      await mount(tester, api);
      expect(find.text('Start trip'), findsNothing);
      expect(find.text('Checking trip…'), findsOneWidget);
      api.pendingCheck!.completeError(StateError('offline'));
      api.pendingCheck = null;
      await tester.pumpAndSettle();
      expect(find.text('Start trip'), findsNothing);
      expect(find.text('Retry trip status'), findsOneWidget);
      api.activeId = null;
      await tester.tap(find.text('Retry trip status'));
      await tester.pumpAndSettle();
      expect(find.text('Start trip'), findsOneWidget);
    },
  );

  testWidgets(
    'rechecks server before starting and redirects a newly active trip to End trip',
    (tester) async {
      final api = ActiveTripApi()..activeId = null;
      await mount(tester, api);
      expect(find.text('Start trip'), findsOneWidget);
      api.activeId = '17';
      await tester.tap(find.text('Start trip'));
      await tester.pumpAndSettle();
      expect(find.byType(StartTripScreen), findsNothing);
      expect(find.text('Closing odometer (km)'), findsOneWidget);
      expect(api.ended, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Start trip'), findsNothing);
      expect(find.text('End trip'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
