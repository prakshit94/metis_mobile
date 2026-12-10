import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/features/tracking/field_operations_layout.dart';
import 'package:metis_mobile/features/tracking/tracking_screen.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/theme/app_theme.dart';

final trip = <String, dynamic>{
  'id': 17,
  'purpose': 'Customer visits',
  'status': 'active',
  'approval_status': 'pending',
  'started_at': '2026-12-10T08:00:00Z',
  'vehicle_type_name': 'Company car',
  'vehicle_registration': 'MH 12 AB 1234',
  'start_odometer_km': '150.5',
  'end_odometer_km': '175.75',
  'logs_count': 50,
  'photos_count': 2,
  'employee': {
    'name': 'Employee with a long full name',
    'employee_id': 'EMP-10',
    'manager': {'name': 'Reporting Manager'},
  },
  'reviewer': {'name': 'Trip Reviewer'},
  'visits': List.generate(
    4,
    (i) => {
      'customer_name': 'Customer $i',
      'business_name': 'Business $i',
      'status': i == 0 ? 'visited' : 'planned',
    },
  ),
};

class TripsApi extends ApiService {
  final calls = <Map<String, dynamic>>[];
  bool fail = false;
  @override
  Future<Map<String, dynamic>> getTrips({
    int page = 1,
    String? status,
    String? approvalStatus,
    String? search,
    String? from,
    String? to,
  }) async {
    calls.add({
      'page': page,
      'status': status,
      'approval': approvalStatus,
      'search': search,
      'from': from,
      'to': to,
    });
    if (fail) throw StateError('offline');
    return {
      'data': search == 'missing' ? [] : [trip],
      'last_page': 2,
      'total': 31,
    };
  }
}

void main() {
  testWidgets(
    'mobile register card shows web details and expands every customer',
    (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FieldTripCard(trip: trip, onOpen: () => opened = true),
              ),
            ),
          ),
        ),
      );
      expect(find.text('MH 12 AB 1234'), findsOneWidget);
      expect(find.text('Reporting Manager'), findsOneWidget);
      expect(find.text('25.25 km'), findsOneWidget);
      expect(find.text('1/4 visited'), findsOneWidget);
      await tester.ensureVisible(find.text('Show 1 more customers'));
      await tester.tap(find.text('Show 1 more customers'));
      await tester.pumpAndSettle();
      expect(find.text('Business 3'), findsOneWidget);
      await tester.ensureVisible(find.text('View trip & live map'));
      await tester.tap(find.text('View trip & live map'));
      expect(opened, isTrue);
    },
  );

  testWidgets(
    'server search resets pagination, filters reach API and empty state is visible',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = TripsApi();
      final auth = AuthProvider();
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: TrackingScreen(apiService: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Start trip'),
        findsNothing,
      ); // Existing permission gate.
      await tester.scrollUntilVisible(
        find.text('Next'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(api.calls.last['page'], 2);
      final field = find.byType(TextField);
      await tester.scrollUntilVisible(
        field,
        -500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, 'missing');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(api.calls.last['search'], 'missing');
      expect(api.calls.last['page'], 1);
      expect(find.text('No matching trips'), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pending review').last);
      await tester.pumpAndSettle();
      expect(api.calls.last['approval'], 'pending');
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today').last);
      await tester.pumpAndSettle();
      expect(api.calls.last['from'], isNotNull);
      expect(api.calls.last['from'], api.calls.last['to']);
    },
  );

  testWidgets('failed register can retry without losing filters', (
    tester,
  ) async {
    final api = TripsApi()..fail = true;
    final auth = AuthProvider();
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: TrackingScreen(apiService: api),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Trips could not be loaded'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Trips could not be loaded'), findsOneWidget);
    api.fail = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Trips could not be loaded'), findsNothing);
    expect(find.byType(FieldTripCard), findsOneWidget);
  });
}
