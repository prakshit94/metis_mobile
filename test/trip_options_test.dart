import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/tracking/start_trip_screen.dart';
import 'package:metis_mobile/services/api_service.dart';

class OptionsApi extends ApiService {
  bool fail = false;
  @override
  Future<List<Map<String, dynamic>>> getTripOptions() async {
    if (fail) throw StateError('offline');
    return [
      {'id': 7, 'kind': 'purpose', 'name': 'Customer visit'},
      {'id': 9, 'kind': 'vehicle', 'name': 'Company car'},
    ];
  }
}

void main() {
  testWidgets('loads purpose and vehicle options into separate selectors', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: StartTripScreen(apiService: OptionsApi())),
    );
    await tester.pumpAndSettle();
    final dropdowns = find.byType(DropdownButtonFormField<String>);
    expect(dropdowns, findsNWidgets(2));
    await tester.tap(dropdowns.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customer visit').last);
    await tester.pumpAndSettle();
    expect(find.text('Customer visit'), findsOneWidget);
    await tester.ensureVisible(dropdowns.last);
    await tester.tap(dropdowns.last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Company car').last);
    await tester.pumpAndSettle();
    expect(find.text('Company car'), findsOneWidget);
  });
  testWidgets('failed loading can be retried', (tester) async {
    final api = OptionsApi()..fail = true;
    await tester.pumpWidget(
      MaterialApp(home: StartTripScreen(apiService: api)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load trip options'), findsOneWidget);
    api.fail = false;
    await tester.tap(find.text('Retry options'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load trip options'), findsNothing);
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
  });
}
