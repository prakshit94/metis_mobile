import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/models/sales_product_policy.dart';

Map<String, dynamic> product([Map<String, dynamic> overrides = const {}]) => {
  'id': 7,
  'is_sku_enabled': true,
  'stock_qty': 10,
  'reserved_qty': 2,
  'pending_qty': 3,
  'available_stock': 5,
  'allow_overselling': false,
  'overselling_qty': 0,
  ...overrides,
};
void main() {
  test(
    'global and selected-warehouse SKU disables never appear in stock results',
    () {
      expect(
        SalesProductPolicy(product({'is_sku_enabled': false}))
            .matchesStockFilter('available'),
        false,
      );
      expect(
        SalesProductPolicy(product({'is_sku_enabled': '0'}))
            .matchesStockFilter('available'),
        false,
      );
      final stocks = [
        {'warehouse_id': 2, 'is_sku_enabled': false, 'available': 5},
        {'warehouse_id': 5, 'is_sku_enabled': true, 'available': 5},
      ];
      expect(
        SalesProductPolicy(
          product({'warehouse_stocks': stocks}),
          warehouseId: '2',
        ).matchesStockFilter('available'),
        false,
      );
      expect(
        SalesProductPolicy(
          product({'warehouse_stocks': stocks}),
          warehouseId: '5',
        ).matchesStockFilter('available'),
        true,
      );
      expect(
        SalesProductPolicy(
          product({'is_sku_enabled': false, 'warehouse_stocks': stocks}),
          warehouseId: '5',
        ).skuEnabled,
        false,
      );
    },
  );
  test('nullable warehouse SKU setting inherits the enabled product', () {
    final policy = SalesProductPolicy(
      product({
        'warehouse_stocks': [
          {'warehouse_id': 2, 'is_sku_enabled': null, 'available': 4},
        ],
      }),
      warehouseId: '2',
    );
    expect(policy.skuEnabled, true);
    expect(policy.maxQuantity, 4);
  });
  test(
    'stock filters use server capacity rather than an overselling flag alone',
    () {
      final exhausted = SalesProductPolicy(
        product({'allow_overselling': true, 'available_stock': 0}),
      );
      expect(exhausted.matchesStockFilter('available'), false);
      expect(exhausted.matchesStockFilter('out-of-stock'), true);
      final available = SalesProductPolicy(product());
      expect(available.matchesStockFilter('available'), true);
      expect(available.matchesStockFilter('out-of-stock'), false);
    },
  );
  test('reservations and pending quantities reduce physical stock and limit additions', () {
    final policy = SalesProductPolicy(product());
    expect(policy.maxQuantity, 5);
    expect(policy.canAdd(4), true);
    expect(policy.canAdd(5), false);
    expect(policy.remainingStock(3), 2);
  });
  test(
    'warehouse overselling false and zero limit override product defaults',
    () {
      final stopped = SalesProductPolicy(
        product({
          'allow_overselling': true,
          'overselling_qty': 20,
          'warehouse_stocks': [
            {'warehouse_id': 2, 'available': 0, 'allow_overselling': false},
          ],
        }),
        warehouseId: '2',
      );
      expect(stopped.maxQuantity, 0);
      final zero = SalesProductPolicy(
        product({
          'allow_overselling': true,
          'overselling_qty': 20,
          'warehouse_stocks': [
            {
              'warehouse_id': 2,
              'available': 0,
              'allow_overselling': true,
              'overselling_qty': 0,
            },
          ],
        }),
        warehouseId: '2',
      );
      expect(zero.maxQuantity, 0);
    },
  );
  test('negative stock consumes configured overselling capacity', () {
    final policy = SalesProductPolicy(
      product({
        'warehouse_stocks': [
          {
            'warehouse_id': 2,
            'available': -3,
            'allow_overselling': true,
            'overselling_qty': 5,
          },
        ],
      }),
      warehouseId: '2',
    );
    expect(policy.maxQuantity, 2);
    expect(policy.remainingStock(0), 0);
    expect(policy.remainingOversell(0), 2);
    expect(policy.canAdd(2), false);
  });
  test('editing adds back original reserved regular lines only in the original warehouse', () {
    final order = {
      'type': 'sale',
      'status': 'pending',
      'warehouse_id': 2,
      'items': [
        {'product_id': 7, 'quantity': 3},
        {'product_id': 7, 'quantity': 9, 'is_gift': true},
      ],
    };
    final record = product({
      'warehouse_stocks': [
        {'warehouse_id': 2, 'available': 5},
        {'warehouse_id': 5, 'available': 1},
      ],
    });
    expect(
      SalesProductPolicy(
        record,
        warehouseId: '2',
        originalOrder: order,
      ).maxQuantity,
      8,
    );
    expect(
      SalesProductPolicy(
        record,
        warehouseId: '5',
        originalOrder: order,
      ).maxQuantity,
      1,
    );
  });
  test(
    'no implicit overselling capacity is granted when overselling is disabled',
    () {
      expect(
        SalesProductPolicy(
          product({'stock_qty': 0, 'reserved_qty': 0, 'pending_qty': 0}),
        ).maxQuantity,
        0,
      );
      expect(
        SalesProductPolicy(
          product({
            'stock_qty': 0,
            'reserved_qty': 0,
            'pending_qty': 0,
            'allow_overselling': true,
          }),
        ).maxQuantity,
        999,
      );
    },
  );
  test(
    'low stock follows physical threshold even when overselling is allowed',
    () {
      final low = SalesProductPolicy(
        product({
          'stock_qty': 2,
          'reserved_qty': 0,
          'pending_qty': 0,
          'min_stock_level': 3,
          'available_stock': 102,
          'allow_overselling': true,
          'overselling_qty': 100,
        }),
      );
      expect(low.matchesStockFilter('low-stock'), true);
      expect(
        SalesProductPolicy(product({'min_stock_level': 3}))
            .matchesStockFilter('low-stock'),
        false,
      );
    },
  );
}
