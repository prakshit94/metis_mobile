import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_management/order_action_form.dart';
import 'package:metis_mobile/features/order_management/order_register_widgets.dart';
import 'package:metis_mobile/theme/app_theme.dart';

import 'order_register_workflow_test.dart'
    show RegisterApi, mountOrders, scrollTo;

class PartialBulkApi extends RegisterApi {
  @override
  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async {
    if (path == '/orders/bulk-status') {
      writes.add({'path': path, 'data': data});
      return {
        'success': true,
        'message': 'Success: 1, Skipped: 1. Error: another order changed.',
      };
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
  testWidgets('warehouse visibility and delivery rate work at 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: OrderWarehouseOperations(
                metadata: {
                  'warehouses': [
                    {'id': 3, 'name': 'Main warehouse'},
                    {'id': 4, 'name': 'Quiet warehouse'},
                  ],
                  'warehouseStats': [
                    {
                      'warehouse_id': 3,
                      'name': 'Main warehouse',
                      'total': 4,
                      'total_amount': 500,
                      'delivered': 2,
                      'delivered_amount': 250,
                    },
                  ],
                  'allowed_filter_statuses': ['delivered'],
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quiet warehouse').last);
    await tester.pumpAndSettle();
    expect(
      find.text('No orders match this warehouse selection.'),
      findsOneWidget,
    );
  });
  testWidgets(
    'confirmation review retains products pricing warehouse and both full addresses',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = RegisterApi()..status = 'pending';
      final order = api.record(1);
      order['billing_address'] = order['shipping_address'];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: OrderActionForm(
            action: 'confirm',
            order: order,
            metadata: api.metadata,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Review products & pricing'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Billing address'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Complete address line two'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Schedule confirmation'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Schedule confirmation'), findsOneWidget);
      expect(api.writes, isEmpty);
    },
  );
  testWidgets(
    'bulk actions use the existing endpoint and keep partial result details',
    (tester) async {
      final api = PartialBulkApi()..status = 'pending';
      await mountOrders(tester, api);
      await scrollTo(tester, find.text('Select orders on this page'));
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Confirmed'));
      await tester.tap(find.text('Confirmed'));
      await tester.pumpAndSettle();
      expect(api.writes, isEmpty);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(api.writes.single['path'], '/orders/bulk-status');
      expect((api.writes.single['data'] as Map)['status'], 'confirmed');
      expect(
        find.text('Success: 1, Skipped: 1. Error: another order changed.'),
        findsOneWidget,
      );
    },
  );
}
