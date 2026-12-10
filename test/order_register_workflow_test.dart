import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/screens/orders_screen.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/theme/app_theme.dart';
import 'package:metis_mobile/features/order_management/order_action_form.dart';
import 'package:metis_mobile/features/order_management/order_register_policy.dart';

class OrdersAuth extends AuthProvider {
  OrdersAuth({this.allowed = true});
  final bool allowed;
  @override
  bool can(String permission) => allowed;
  @override
  Map<String, dynamic>? get user => {'id': 1, 'name': 'Field employee'};
}

class RegisterApi extends ApiService {
  final queries = <Map<String, dynamic>>[];
  final writes = <Map<String, dynamic>>[];
  bool failWrite = false;
  String status = 'dispatched';
  int? forceLastPage;
  Map<String, dynamic> record(int page) => {
    'id': page,
    'party_id': 90626,
    'order_no': 'ORDER-$page',
    'status': status,
    'lifecycle_status': status,
    'order_date': '2026-12-10T12:00:00Z',
    'net_amount': 1250,
    'items_count': 1,
    'party': {
      'firstname': 'Full customer with a very long name',
      'phone': '9876543210',
      'company_name': 'Customer business',
    },
    'warehouse': {'name': 'Main warehouse'},
    'placed_by': {'name': 'Original employee'},
    'shipping_address': {
      'address_line_1': 'Full address line one',
      'address_line_2': 'Complete address line two',
      'village_name': 'Full Village',
      'taluka': 'Full Taluka',
      'district': 'Full District',
      'state': 'Gujarat',
      'pincode': '123456',
      'village': {
        'village_name': 'Full Village',
        'taluka_name': 'Full Taluka',
        'district_name': 'Full District',
        'services': [],
      },
    },
    'items': [
      {
        'product_id': 8,
        'quantity': 2,
        'unit_price': 625,
        'total_amount': 1250,
        'product': {'id': 8, 'name': 'Ordered product', 'sku': 'SKU-8'},
      },
    ],
    'shipments': [
      {
        'id': 77,
        'carrier_name': 'Mapped carrier',
        'tracking_no': '000123',
        'events': [
          {'event_name': 'Booked', 'description': 'Shipment booked'},
        ],
      },
    ],
  };
  Map<String, dynamic> get metadata => {
    'stats': {'total': 26, 'total_amount': 32500, 'dispatched': 26},
    'trends': [
      {'date': 'Thu', 'orders': 3, 'revenue': 3750},
    ],
    'allowed_filter_statuses': OrderRegisterPolicy.statuses,
    'warehouseStats': [],
    'products': [
      {'id': 8, 'name': 'Ordered product', 'sku': 'SKU-8'},
    ],
    'warehouses': [
      {'id': 3, 'name': 'Main warehouse'},
    ],
    'carriers': ['Mapped carrier'],
    'carrierProvidersMap': {
      'Mapped carrier': [
        {'id': 5, 'name': 'Provider', 'priority': 1},
      ],
    },
    'reasons': {
      'return': [
        {'reason': 'Damaged'},
      ],
      'cancel': [
        {'reason': 'Customer cancelled'},
      ],
      'reschedule': [
        {'reason': 'Customer busy'},
      ],
      'delivery_failure': [
        {'reason': 'Customer not available'},
      ],
    },
    'states': ['Gujarat'],
    'districts': ['Full District'],
    'talukas': [],
    'villages': [],
  };
  @override
  Future<Map<String, dynamic>> getOrders({
    Map<String, dynamic>? queryParameters,
  }) async {
    queries.add({...?queryParameters});
    final page = queryParameters?['page'] as int? ?? 1;
    return {
      ...metadata,
      'orders': {
        'data': queryParameters?['search'] == 'missing' ? [] : [record(page)],
        'current_page': page,
        'last_page': forceLastPage ?? 2,
        'total': 26,
      },
    };
  }

  @override
  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async {
    if (data == null && path.startsWith('/orders/')) {
      return {'order': record(int.parse(path.split('/').last))};
    }
    writes.add({'path': path, 'data': data, 'method': method});
    if (failWrite) {
      throw const ApiActionException(
        'Return quantity exceeds the remaining quantity sold.',
      );
    }
    return {'success': true, 'message': 'Request saved by backend'};
  }
}

Future<void> mountOrders(
  WidgetTester tester,
  RegisterApi api, {
  bool allowed = true,
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 850);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = OrdersAuth(allowed: allowed);
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: OrdersScreen(apiService: api),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 400,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets(
      'register fits ${width.toInt()}px and follows server pagination even on short pages',
      (tester) async {
        final api = RegisterApi();
        await mountOrders(tester, api, width: width);
        expect(api.queries.first['limit'], 25);
        expect(api.queries.first['date'], '30d');
        expect(api.queries.first['include_options'], 1);
        await scrollTo(tester, find.text('Next'));
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(api.queries.last['page'], 2);
        await scrollTo(tester, find.text('Page 2 of 2 · 26 results'));
        expect(find.text('Page 2 of 2 · 26 results'), findsOneWidget);
      },
    );
  }
  testWidgets('unauthorized register performs no requests', (tester) async {
    final api = RegisterApi();
    await mountOrders(tester, api, allowed: false);
    expect(api.queries, isEmpty);
    expect(
      find.text('You do not have permission to view orders.'),
      findsOneWidget,
    );
  });
  testWidgets('search debounces backend query and resets the current page', (
    tester,
  ) async {
    final api = RegisterApi();
    await mountOrders(tester, api);
    await scrollTo(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    expect(api.queries.last['search'], 'missing');
    expect(api.queries.last['page'], 1);
    await scrollTo(tester, find.text('No matching orders'));
    expect(find.text('No matching orders'), findsOneWidget);
  });
  testWidgets(
    'return uses request endpoint with quantities and backend errors retain the order',
    (tester) async {
      final api = RegisterApi()..failWrite = true;
      await mountOrders(tester, api);
      await scrollTo(tester, find.byTooltip('Order actions'));
      await tester.tap(find.byTooltip('Order actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request return').last);
      await tester.pumpAndSettle();
      expect(find.byType(OrderActionForm), findsOneWidget);
      await scrollTo(tester, find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Damaged').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Request return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(api.writes.single['path'], '/returns');
      expect((api.writes.single['data'] as Map)['items'], [
        {'product_id': 8, 'requested_qty': 2.0},
      ]);
      expect(
        find.text('Return quantity exceeds the remaining quantity sold.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(api.writes.length, 1);
    },
  );
  testWidgets('clearing status filters sends the explicit empty sentinel', (
    tester,
  ) async {
    final api = RegisterApi();
    await mountOrders(tester, api);
    await scrollTo(tester, find.text('Filters & sort'));
    await tester.tap(find.text('Filters & sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear selections'));
    await tester.pump();
    await tester.tap(find.text('Apply 0 selections'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(api.queries.last['status'], '__no_status_selected__');
  });
}
