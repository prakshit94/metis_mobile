import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/features/order_entry/order_entry_screen.dart';
import 'package:metis_mobile/providers/workspace_navigation.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/theme/app_theme.dart';

import 'order_entry_test.dart' show OrderFixtureApi;

class CallFixtureApi extends OrderFixtureApi {
  bool fail = false;
  int calls = 0;
  @override
  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async {
    if (path == '/call-tags') {
      return switch (query?['level']) {
        1 => [
          {'id': 1, 'name': 'Discussion'},
        ],
        2 => [
          {'id': 2, 'name': 'Product enquiry'},
        ],
        _ => [],
      };
    }
    if (path == '/call-tags/2/form') return [];
    if (path == '/call-logs') {
      calls++;
      if (fail) throw const ApiActionException('Could not record the call');
      return {'success': true};
    }
    return super.orderWorkspaceRequest(
      path,
      query: query,
      data: data,
      method: method,
    );
  }
}

void main() {
  Future<WorkspaceNavigation> openCall(
    WidgetTester tester,
    CallFixtureApi api,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final navigation = WorkspaceNavigation()..select(3);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: navigation,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (root) => Scaffold(
              body: Column(
                children: [
                  const Text('Home root'),
                  TextButton(
                    onPressed: () => Navigator.push(
                      root,
                      MaterialPageRoute(
                        builder: (profile) => Scaffold(
                          body: Column(
                            children: [
                              const Text('Customer profile wrapper'),
                              TextButton(
                                onPressed: () => Navigator.push(
                                  profile,
                                  MaterialPageRoute(
                                    builder: (_) => OrderEntryScreen(
                                      customerId: 90626,
                                      api: api,
                                    ),
                                  ),
                                ),
                                child: const Text('Open workspace'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Open profile'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open workspace'));
    await tester.pumpAndSettle();
    // A successful call must close the workspace even when an order draft is dirty.
    await tester.scrollUntilVisible(
      find.byTooltip('Add one'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byTooltip('Add one'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add one'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Record call'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Record call'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record call'));
    await tester.pumpAndSettle();
    return navigation;
  }

  Future<void> fillTags(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('0-')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discussion').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('1-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Product enquiry').last);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'successful call closes customer and order routes and selects Home',
    (tester) async {
      final api = CallFixtureApi();
      final navigation = await openCall(tester, api);
      await fillTags(tester);
      await tester.tap(find.text('Save call log'));
      await tester.pumpAndSettle();
      expect(api.calls, 1);
      expect(navigation.index, 0);
      expect(find.text('Home root'), findsOneWidget);
      expect(find.text('Customer profile wrapper'), findsNothing);
      expect(find.text('Create order'), findsNothing);
      expect(find.text('Discard this order draft?'), findsNothing);
      expect(find.text('Call recorded successfully'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'failed call stays on the form and preserves customer/order navigation',
    (tester) async {
      final api = CallFixtureApi()..fail = true;
      final navigation = await openCall(tester, api);
      await fillTags(tester);
      await tester.tap(find.text('Save call log'));
      await tester.pumpAndSettle();
      expect(api.calls, 1);
      expect(navigation.index, 3);
      expect(find.text('Record customer call'), findsOneWidget);
      expect(find.text('Could not record the call'), findsOneWidget);
      expect(find.text('Call recorded successfully'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Review order • 1 units'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('missing call tags do not close the profile or submit a call', (
    tester,
  ) async {
    final api = CallFixtureApi();
    final navigation = await openCall(tester, api);
    await tester.tap(find.text('Save call log'));
    await tester.pumpAndSettle();
    expect(api.calls, 0);
    expect(navigation.index, 3);
    expect(find.text('Select a category and subject.'), findsOneWidget);
    expect(find.text('Record customer call'), findsOneWidget);
  });
  testWidgets(
    'order placement opens the customer call and saving it returns Home',
    (tester) async {
      final api = CallFixtureApi();
      final navigation = await openCall(tester, api);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order • 1 units'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(find.text('Record customer call'), findsOneWidget);
      expect(api.placements, 1);
      await fillTags(tester);
      await tester.tap(find.text('Save call log'));
      await tester.pumpAndSettle();
      expect(api.calls, 1);
      expect(api.placements, 1);
      expect(navigation.index, 0);
      expect(find.text('Home root'), findsOneWidget);
      expect(find.text('Call recorded successfully'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
