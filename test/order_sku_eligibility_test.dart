import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_entry/order_entry_screen.dart';
import 'package:metis_mobile/theme/app_theme.dart';

import 'order_entry_test.dart' show OrderFixtureApi;

class SkuFixture extends OrderFixtureApi {
  bool multipleWarehouses = false;
  @override
  Future<Map<String, dynamic>> getOrderCreateOptions(int id) async {
    final options = await super.getOrderCreateOptions(id);
    if (multipleWarehouses) {
      options['warehouses'] = [
        {'id': 2, 'name': 'Main warehouse'},
        {'id': 5, 'name': 'East warehouse'},
      ];
    }
    return options;
  }

  @override
  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async {
    if (path != '/products-search-api') {
      return super.orderWorkspaceRequest(
        path,
        query: query,
        data: data,
        method: method,
      );
    }
    final warehouse = '${query?['warehouse_id'] ?? 2}';
    final records = <Map<String, dynamic>>[
      {
        'id': 7,
        'name': 'Eligible product',
        'selling_price': 100,
        'is_sku_enabled': true,
        'stock_qty': 5,
        'available_stock': 5,
        'warehouse_stocks': [
          {
            'warehouse_id': int.parse(warehouse),
            'available': 5,
            'is_sku_enabled': warehouse != '5',
          },
        ],
      },
      {
        'id': 8,
        'name': 'Globally disabled product',
        'is_sku_enabled': false,
        'stock_qty': 10,
        'available_stock': 10,
      },
      {
        'id': 9,
        'name': 'Warehouse disabled product',
        'is_sku_enabled': true,
        'stock_qty': 10,
        'available_stock': 10,
        'warehouse_stocks': [
          {
            'warehouse_id': int.parse(warehouse),
            'available': 10,
            'is_sku_enabled': false,
          },
        ],
      },
      {
        'id': 10,
        'name': 'Exhausted product',
        'is_sku_enabled': true,
        'stock_qty': 0,
        'available_stock': 0,
        'allow_overselling': true,
        'overselling_qty': 0,
        'warehouse_stocks': [
          {
            'warehouse_id': int.parse(warehouse),
            'available': 0,
            'allow_overselling': true,
            'overselling_qty': 0,
          },
        ],
      },
    ];
    if (query?['ids'] != null) {
      final ids = '${query!['ids']}'.split(',');
      // The shared endpoint excludes disabled warehouse SKUs during fresh ID lookup.
      final fresh = records
          .where(
            (p) =>
                ids.contains('${p['id']}') &&
                p['is_sku_enabled'] == true &&
                !(warehouse == '5' && p['id'] == 7),
          )
          .toList();
      return {'data': fresh, 'total': fresh.length, 'last_page': 1};
    }
    return {'data': records, 'total': records.length, 'last_page': 1};
  }
}

void main() {
  Future<void> open(WidgetTester tester, SkuFixture api) async {
    tester.view.physicalSize = const Size(390, 844);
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

  Future<void> reveal(
    WidgetTester tester,
    Finder finder, {
    double delta = 300,
  }) async {
    await tester.scrollUntilVisible(
      finder,
      delta,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Available results hide product/warehouse disables and exhausted capacity',
    (tester) async {
      await open(tester, SkuFixture());
      await reveal(tester, find.text('Eligible product'));
      expect(find.text('Globally disabled product'), findsNothing);
      expect(find.text('Warehouse disabled product'), findsNothing);
      expect(find.text('Exhausted product'), findsNothing);
      final stock = find.byKey(
        const ValueKey('Stock-available-available,low-stock,out-of-stock'),
      );
      await reveal(tester, stock, delta: -300);
      await tester.tap(stock);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Out of stock').last);
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Exhausted product'));
      expect(find.text('Eligible product'), findsNothing);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.add_circle_outline),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'warehouse change removes an off-page selected SKU disabled in the new warehouse',
    (tester) async {
      await open(tester, SkuFixture()..multipleWarehouses = true);
      final warehouse = find.byKey(const ValueKey('Warehouse-null-2,5'));
      await reveal(tester, warehouse);
      await tester.tap(warehouse);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main warehouse').last);
      await tester.pumpAndSettle();
      await reveal(tester, find.byTooltip('Add one'));
      await tester.tap(find.byTooltip('Add one'));
      await tester.pumpAndSettle();
      expect(find.text('Review order • 1 units'), findsOneWidget);
      final next = find.byKey(const ValueKey('Warehouse-2-2,5'));
      await reveal(tester, next, delta: -300);
      await tester.tap(next);
      await tester.pumpAndSettle();
      await tester.tap(find.text('East warehouse').last);
      await tester.pumpAndSettle();
      expect(find.text('Review order • 0 units'), findsOneWidget);
      expect(
        find.textContaining('1 unavailable product(s) removed'),
        findsWidgets,
      );
      expect(find.text('Eligible product'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
