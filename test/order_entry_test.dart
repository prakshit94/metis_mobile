import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_entry/order_entry_screen.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/theme/app_theme.dart';

class OrderFixtureApi extends ApiService {
  Map<String, dynamic>? preview, submitted;
  bool incompleteQuote = false;
  bool failPlacement = false;
  int placements = 0;
  final searches = <Map<String, dynamic>>[];
  @override
  Future<Map<String, dynamic>> getOrderCreateOptions(int id) async => {
    'initialCustomer': {
      'id': id,
      'firstname': 'Asha',
      'lastname': 'Patel',
      'phone': '9876543210',
      'wallet_balance': 120,
      'addresses': [
        {
          'id': 11,
          'label': 'Farm',
          'address_line_1': 'Farm road',
          'village_id': 1,
        },
        {
          'id': 12,
          'label': 'Office',
          'address_line_1': 'Office road',
          'village_id': 2,
        },
      ],
      'orders': [],
      'wallet_transactions': [],
      'referrals': [],
      'call_logs': [],
    },
    'warehouses': [
      {'id': 2, 'name': 'Main warehouse'},
    ],
    'activeOffers': [
      {'id': 3, 'name': 'Harvest gift'},
    ],
    'activeCoupons': [
      {'code': 'SAVE10'},
    ],
    'categories': [],
    'cancelReasons': [],
    'rescheduleReasons': [],
  };
  @override
  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async {
    if (path == '/call-tags') return [];
    if (path == '/products-search-api') {
      searches.add(Map<String, dynamic>.from(query!));
      return {
        'data': [
          {
            'id': 7,
            'name': 'Premium crop nutrition',
            'sku': 'CROP-7',
            'selling_price': 100,
            'available_stock': 15,
            'stock_qty': 15,
            'is_sku_enabled': true,
            'allow_overselling': false,
          },
        ],
        'last_page': 1,
        'total': 1,
      };
    }
    if (path == '/orders/54/edit-options') {
      return {
        'initialOrder': {
          'id': 54,
          'type': 'sale',
          'status': 'pending',
          'warehouse_id': 2,
          'shipping_address_id': 12,
          'billing_address_id': 11,
          'order_date': '2026-12-01',
          'items': [
            {
              'product_id': 7,
              'quantity': 2,
              'is_gift': false,
              'product': {
                'id': 7,
                'name': 'Premium crop nutrition',
                'selling_price': 100,
              },
            },
          ],
        },
      };
    }
    if (path == '/orders/54' && method == 'PUT') {
      submitted = Map.from(data!);
      return {'success': true};
    }
    throw StateError('Unexpected request: $path');
  }

  @override
  Future<Map<String, dynamic>> previewOrder(Map<String, dynamic> data) async {
    preview = jsonDecode(jsonEncode(data));
    return {
      'quote_hash': incompleteQuote ? '' : 'a' * 64,
      'items': [
        {'product_id': 7, 'quantity': 1, 'total_amount': 100},
        {'product_id': 99, 'quantity': 1, 'is_gift': true, 'total_amount': 0},
      ],
      'subtotal': 100,
      'tax_amount': 18,
      'total_discount': 10,
      'grand_total': 108,
      'wallet_amount_used': 0,
      'payable': 108,
      'cashback_earned': 5,
    };
  }

  @override
  Future<Map<String, dynamic>> placeOrder(Map<String, dynamic> data) async {
    placements++;
    if (failPlacement) {
      throw const ApiActionException('Order could not be recorded');
    }
    submitted = Map.from(data);
    return {'success': true};
  }
}

class MissingWarehouseFixture extends OrderFixtureApi {
  @override
  Future<Map<String, dynamic>> getOrderCreateOptions(int id) async {
    final options = await super.getOrderCreateOptions(id);
    options['warehouses'] = [
      {'id': 2, 'name': 'Main warehouse'},
      {'id': 5, 'name': 'East warehouse'},
    ];
    return options;
  }
}

void main() {
  Future<void> open(
    WidgetTester tester,
    OrderFixtureApi api,
    double width,
  ) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: OrderEntryScreen(customerId: 90626, api: api),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in [320.0, 390.0, 1280.0]) {
    testWidgets(
      'order entry fits ${width.toInt()}px and quotes all gifts before submission',
      (tester) async {
        final api = OrderFixtureApi();
        await open(tester, api, width);
        expect(find.text('Asha Patel'), findsOneWidget);
        expect(api.searches.single['warehouse_id'], '2');
        expect(api.searches.single['exclude_future_orders'], 1);
        await tester.scrollUntilVisible(
          find.byTooltip('Add one'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.byTooltip('Add one'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Add one'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Review order • 1 units'));
        await tester.pumpAndSettle();
        expect(find.text('Review your order'), findsOneWidget);
        expect(find.text('1 units • Gift'), findsOneWidget);
        expect(find.text('₹108.00'), findsNWidgets(2));
        expect(api.preview!['shipping_address_id'], '11');
        expect(api.preview!['billing_address_id'], '11');
        expect(api.preview!['items'], hasLength(1));
        expect(api.submitted, isNull);
        await tester.tap(find.text('Place order'));
        await tester.pumpAndSettle();
        expect(api.submitted!['expected_quote'], 'a' * 64);
        expect(api.submitted!['expected_wallet_amount'], 0);
        expect(find.text('Order recorded successfully'), findsOneWidget);
        expect(find.text('Record customer call'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('review rejects missing products without sending a quote', (
    tester,
  ) async {
    final api = OrderFixtureApi();
    await open(tester, api, 390);
    await tester.tap(find.text('Review order • 0 units'));
    await tester.pumpAndSettle();
    expect(api.preview, isNull);
    expect(api.submitted, isNull);
  });
  testWidgets(
    'billing, coupon, offer, wallet and future scheduling survive quote review',
    (tester) async {
      final api = OrderFixtureApi();
      await open(tester, api, 390);
      Future<void> tapVisible(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tapVisible(find.text('Bill to shipping address'));
      await tapVisible(find.byKey(const ValueKey('Billing address-11-11,12')));
      await tester.tap(find.text('Office').last);
      await tester.pumpAndSettle();
      await tapVisible(find.byTooltip('Add one'));
      await tapVisible(find.byKey(const ValueKey('Offer-null-3')));
      await tester.tap(find.text('Harvest gift').last);
      await tester.pumpAndSettle();
      final coupon = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Coupon code',
      );
      await tester.ensureVisible(coupon);
      await tester.pumpAndSettle();
      await tester.enterText(coupon, 'SAVE10');
      await tapVisible(find.text('Use available wallet balance'));
      await tapVisible(find.text('Schedule as a future order'));
      await tester.tap(find.text('Review order • 1 units'));
      await tester.pumpAndSettle();
      expect(api.preview!['billing_address_id'], '12');
      expect(api.preview!['selected_offer_id'], '3');
      expect(api.preview!['coupon_code'], 'SAVE10');
      expect(api.preview!['use_wallet_balance'], true);
      expect(api.preview!['status'], 'future_order');
      expect(api.preview!['future_order_date'], isNotEmpty);
      await tester.tap(find.text('Edit order'));
      await tester.pumpAndSettle();
      expect(api.submitted, isNull);
      expect(find.text('Review order • 1 units'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'existing order keeps customer and separate addresses and uses guarded update',
    (tester) async {
      final api = OrderFixtureApi();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderEntryScreen(
                      customerId: 90626,
                      orderId: 54,
                      api: api,
                    ),
                  ),
                ),
                child: const Text('Open existing order'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open existing order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review changes • 2 units'));
      await tester.pumpAndSettle();
      expect(api.preview!['order_id'], 54);
      expect(api.preview!['party_id'], 90626);
      expect(api.preview!['shipping_address_id'], '12');
      expect(api.preview!['billing_address_id'], '11');
      expect(api.preview!['items'].single['quantity'], 2);
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(api.submitted!['expected_quote'], 'a' * 64);
      expect(find.text('Open existing order'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('incomplete server quotes cannot be submitted', (tester) async {
    final api = OrderFixtureApi()..incompleteQuote = true;
    await open(tester, api, 390);
    await tester.scrollUntilVisible(
      find.byTooltip('Add one'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byTooltip('Add one'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review order • 1 units'));
    await tester.pumpAndSettle();
    expect(find.text('Place order'), findsNothing);
    expect(api.submitted, isNull);
    expect(find.textContaining('incomplete quote'), findsWidgets);
  });
  testWidgets(
    'review prompts for missing warehouse before requesting a server quote',
    (tester) async {
      final api = MissingWarehouseFixture();
      await open(tester, api, 390);
      await tester.scrollUntilVisible(
        find.byTooltip('Add one'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order • 1 units'));
      await tester.pumpAndSettle();
      expect(find.text('Complete delivery details'), findsOneWidget);
      expect(api.preview, isNull);
      expect(api.submitted, isNull);
      await tester.tap(find.text('Continue to review'));
      await tester.pumpAndSettle();
      expect(find.text('Select Warehouse to continue'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('Warehouse-null')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('East warehouse').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to review'));
      await tester.pumpAndSettle();
      expect(find.text('Review your order'), findsOneWidget);
      expect(api.preview!['warehouse_id'], '5');
      expect(api.submitted, isNull);
      expect(find.byKey(const ValueKey('final-payable')), findsOneWidget);
      await tester.tap(find.text('Edit order'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'failed order placement keeps the draft and does not open call recording',
    (tester) async {
      final api = OrderFixtureApi()..failPlacement = true;
      await open(tester, api, 390);
      await tester.scrollUntilVisible(
        find.byTooltip('Add one'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order • 1 units'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(api.placements, 1);
      expect(api.submitted, isNull);
      expect(find.text('Record customer call'), findsNothing);
      expect(find.text('Review order • 1 units'), findsOneWidget);
      expect(find.textContaining('Order could not be recorded'), findsWidgets);
    },
  );
  testWidgets(
    'closing the post-order call form does not place the order again',
    (tester) async {
      final api = OrderFixtureApi();
      await open(tester, api, 390);
      await tester.scrollUntilVisible(
        find.byTooltip('Add one'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order • 1 units'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(find.text('Record customer call'), findsOneWidget);
      expect(api.placements, 1);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Review order • 0 units'), findsOneWidget);
      expect(api.placements, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
