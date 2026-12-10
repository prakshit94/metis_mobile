import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_management/order_register_policy.dart';

void main() {
  test('default register matches web six statuses, 30-day boundaries and descending ID', () {
    final query = OrderRegisterFilters().query(now: DateTime(2026, 12, 10));
    expect(query, {
      'status': 'pending,unfulfillable,pending_confirmation,confirmed,processing,ready_to_ship',
      'date': '30d',
      'from_date': '2026-11-10',
      'to_date': '2026-12-10',
      'limit': 25,
      'page': 1,
      'sort_field': 'id',
      'sort_direction': 'desc',
    });
  });
  test('empty statuses are explicit and custom/order dispatch dates stay independent', () {
    final filters = OrderRegisterFilters()
      ..statuses = []
      ..date = 'custom'
      ..customDates = DateTimeRange(
        start: DateTime(2026, 11, 1),
        end: DateTime(2026, 11, 2),
      )
      ..dispatchDates = DateTimeRange(
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 3),
      );
    final q = filters.query();
    expect(q['status'], '__no_status_selected__');
    expect(q['from_date'], '2026-11-01');
    expect(q['dispatch_from_date'], '2026-12-01');
    expect(q.containsKey('date'), false);
    final copy = filters.copy();
    copy.statuses.add('delivered');
    copy.choices['state']!.add('Gujarat');
    expect(filters.statuses, isEmpty);
    expect(filters.choices['state'], isEmpty);
  });
  test(
    'lifecycle overlays and permissions govern actions, not raw status alone',
    () {
      const order = {
        'status': 'dispatched',
        'lifecycle_status': 'return_requested',
      };
      expect(
        OrderRegisterPolicy.actions(order, (_) => true),
        isNot(contains('deliver')),
      );
      expect(
        OrderRegisterPolicy.actions({'status': 'delivered'}, (_) => true),
        isNot(contains('cancel')),
      );
      expect(
        OrderRegisterPolicy.actions({'status': 'delivered'}, (_) => true),
        isNot(contains('return')),
      );
      expect(
        OrderRegisterPolicy.actions({
          'status': 'dispatched',
        }, (p) => p == 'orders.return'),
        isNot(contains('return')),
      );
      expect(
        OrderRegisterPolicy.actions({
          'status': 'dispatched',
          'lifecycle_status': 'delivery_attempted',
        }, (_) => true),
        containsAll(['deliver', 'return']),
      );
      expect(OrderRegisterPolicy.actions({'status': 'pending'}, (_) => false), [
        'view',
        'items',
      ]);
    },
  );
  test(
    'shipping uses only active available village mappings in priority order',
    () {
      final order = {
        'shipping_address': {
          'village': {
            'services': [
              {
                'name': 'Second',
                'is_active': 1,
                'pivot': {'is_available': 1, 'priority': 2},
              },
              {
                'name': 'Disabled',
                'is_active': 0,
                'pivot': {'is_available': 1, 'priority': 0},
              },
              {
                'name': 'Unavailable',
                'is_active': 1,
                'pivot': {'is_available': 0, 'priority': 0},
              },
              {
                'name': 'First',
                'is_active': true,
                'pivot': {'is_available': '1', 'priority': 1},
              },
            ],
          },
        },
      };
      expect(OrderRegisterPolicy.carriers(order).map((s) => s['name']), [
        'First',
        'Second',
      ]);
      expect(OrderRegisterPolicy.carriers({}), isEmpty);
    },
  );
  test(
    'bulk eligibility excludes unfulfillable confirmation and pending returns',
    () {
      final records = <Map>[
        {'id': 1, 'status': 'pending'},
        {'id': 2, 'status': 'pending', 'lifecycle_status': 'unfulfillable'},
        {
          'id': 3,
          'status': 'dispatched',
          'lifecycle_status': 'return_requested',
        },
        {'id': 4, 'status': 'dispatched'},
      ];
      expect(
        OrderRegisterPolicy.eligibleBulk(
          records,
          'confirmed',
        ).map((o) => o['id']),
        [1],
      );
      expect(
        OrderRegisterPolicy.eligibleBulk(records, 'return').map((o) => o['id']),
        [4],
      );
    },
  );
  test(
    'payment labels use invoice authority and only completed invoice payments',
    () {
      expect(OrderRegisterPolicy.paymentStatus({}), 'no_invoice');
      final order = {
        'invoice': {
          'status': 'unpaid',
          'payment_status': 'partially_paid',
          'payments': [
            {'amount': 30, 'status': 'completed'},
            {'amount': 70, 'status': 'pending'},
          ],
        },
      };
      expect(OrderRegisterPolicy.paymentStatus(order), 'partially_paid');
      expect(OrderRegisterPolicy.paid(order), 30);
    },
  );
  test('revert follows previous eligible status from newest history', () {
    final order = {
      'status': 'return_requested',
      'status_logs': [
        {'id': 9, 'status': 'dispatched'},
        {'id': 10, 'status': 'delivered'},
      ],
    };
    expect(OrderRegisterPolicy.revertTarget(order), 'delivered');
    expect(
      OrderRegisterPolicy.revertTarget({'status': 'delivered'}),
      'dispatched',
    );
    expect(OrderRegisterPolicy.revertTarget({'status': 'returned'}), isNull);
  });
}
