import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

Map<String, dynamic> orderMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
List<Map<String, dynamic>> orderRows(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : [];
String orderText(dynamic value, [String fallback = '—']) =>
    value == null || '$value'.trim().isEmpty ? fallback : '$value';
double orderNumber(dynamic value) => double.tryParse('$value') ?? 0;
bool orderFlag(dynamic value) => value == true || value == 1 || value == '1';
String orderLabel(String value) => value
    .split('_')
    .where((s) => s.isNotEmpty)
    .map((s) => s[0].toUpperCase() + s.substring(1))
    .join(' ');
String orderMoney(dynamic value) => '₹${orderNumber(value).toStringAsFixed(2)}';
String orderDate(dynamic value) {
  final date = DateTime.tryParse('$value')?.toLocal();
  if (date == null) return orderText(value);
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String orderDay(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class OrderRegisterPolicy {
  static const statuses = [
    'future_order',
    'pending',
    'unfulfillable',
    'pending_confirmation',
    'confirmed',
    'processing',
    'ready_to_ship',
    'dispatched',
    'delivery_attempted',
    'delivered',
    'return_requested',
    'returned',
    'cancelled',
  ];
  static const defaultStatuses = [
    'pending',
    'unfulfillable',
    'pending_confirmation',
    'confirmed',
    'processing',
    'ready_to_ship',
  ];
  static const paymentStatuses = [
    'paid',
    'unpaid',
    'partially_paid',
    'refunded',
    'partially_refunded',
    'cancelled',
    'no_invoice',
  ];
  static String status(Map order) => orderText(
    order['lifecycle_status'],
    orderText(order['status'], 'unknown'),
  );
  static String customer(Map order) {
    final p = orderMap(order['party']);
    final name = [
      'firstname',
      'middlename',
      'lastname',
    ].map((k) => orderText(p[k], '')).where((s) => s.isNotEmpty).join(' ');
    return name.isEmpty ? orderText(p['company_name'], 'Customer') : name;
  }

  static String paymentStatus(Map order) {
    final invoice = orderMap(order['invoice']);
    return invoice.isEmpty
        ? 'no_invoice'
        : orderText(
            invoice['payment_status'],
            orderText(invoice['status'], 'unpaid'),
          );
  }

  static double paid(Map order) =>
      orderRows(orderMap(order['invoice'])['payments'])
          .where((p) => p['status'] == 'completed')
          .fold(0, (sum, p) => sum + orderNumber(p['amount']));
  static Color color(String status) => switch (status) {
    'delivered' || 'paid' => AppTheme.success,
    'cancelled' || 'returned' || 'unfulfillable' => AppTheme.danger,
    'dispatched' || 'ready_to_ship' => AppTheme.info,
    'pending' ||
    'pending_confirmation' ||
    'delivery_attempted' ||
    'partially_paid' => AppTheme.warning,
    'confirmed' || 'processing' || 'return_requested' => AppTheme.primary,
    _ => AppTheme.secondary,
  };
  static List<String> actions(Map order, bool Function(String) can) {
    final s = status(order);
    final result = <String>['view', 'items'];
    void add(String action, bool eligible, String permission) {
      if (eligible && can(permission)) result.add(action);
    }

    add(
      'edit',
      ![
        'cancelled',
        'delivered',
        'returned',
        'return_requested',
        'dispatched',
        'delivery_attempted',
      ].contains(s),
      'orders.edit',
    );
    add(
      'confirm',
      ['pending', 'pending_confirmation', 'unfulfillable'].contains(s),
      'orders.confirm',
    );
    add('processing', s == 'confirmed', 'orders.processing');
    add('ship', s == 'processing', 'orders.ship');
    add('dispatch', s == 'ready_to_ship', 'orders.dispatch');
    add(
      'deliver',
      ['dispatched', 'delivery_attempted'].contains(s),
      'orders.deliver',
    );
    // Return requests use /returns, never the direct inventory-restocking /return action.
    add(
      'return',
      ['dispatched', 'delivery_attempted'].contains(s) && can('orders.return'),
      'returns.create',
    );
    add(
      'cancel',
      [
        'pending',
        'unfulfillable',
        'pending_confirmation',
        'confirmed',
        'processing',
        'ready_to_ship',
      ].contains(s),
      'orders.cancel',
    );
    add('revert-status', revertTarget(order) != null, 'orders.revert_status');
    final printable = [
      'processing',
      'ready_to_ship',
      'dispatched',
      'delivered',
      'delivery_attempted',
    ].contains(s);
    add('invoice-pdf', printable, 'orders.invoice_pdf');
    add('cod-pdf', printable, 'orders.cod');
    final shipment = orderRows(order['shipments']).firstOrNull;
    add(
      'shipping-label',
      printable &&
          orderText(shipment?['carrier_name'], '').toLowerCase() ==
              'india post' &&
          orderText(shipment?['tracking_no'], '').isNotEmpty,
      'orders.shipping_label',
    );
    add('receipt', true, 'orders.receipt');
    add(
      'generate-invoice',
      printable && orderMap(order['invoice']).isEmpty,
      'orders.generate_invoice',
    );
    add(
      'edit-shipment',
      orderRows(order['shipments']).isNotEmpty &&
          !['returned', 'cancelled'].contains(s),
      'shipping-edit',
    );
    return result;
  }

  static String? revertTarget(Map order) {
    final s = status(order);
    if (s == 'return_requested') {
      final logs = orderRows(order['status_logs']);
      logs.sort((a, b) => orderNumber(b['id']).compareTo(orderNumber(a['id'])));
      return logs
              .where((l) => ['delivered', 'dispatched'].contains(l['status']))
              .firstOrNull?['status']
              ?.toString() ??
          'delivered';
    }
    return const {
      'confirmed': 'pending',
      'processing': 'confirmed',
      'ready_to_ship': 'processing',
      'dispatched': 'ready_to_ship',
      'delivered': 'dispatched',
      'cancelled': 'pending',
    }[s];
  }

  static List<Map<String, dynamic>> carriers(Map order) {
    final services =
        orderRows(
              orderMap(
                orderMap(order['shipping_address'])['village'],
              )['services'],
            )
            .where(
              (s) =>
                  orderFlag(s['is_active']) &&
                  orderFlag(orderMap(s['pivot'])['is_available']),
            )
            .toList();
    services.sort((a, b) {
      final priority = orderNumber(orderMap(a['pivot'])['priority'])
          .compareTo(orderNumber(orderMap(b['pivot'])['priority']));
      return priority == 0
          ? orderText(a['name']).compareTo(orderText(b['name']))
          : priority;
    });
    return services;
  }

  static const actionLabels = {
    'return-bulk': 'Request returns',
    'view': 'View order',
    'items': 'View products',
    'edit': 'Edit order',
    'confirm': 'Review & confirm',
    'processing': 'Process order',
    'ship': 'Ready to ship',
    'dispatch': 'Dispatch',
    'deliver': 'Deliver / schedule',
    'return': 'Request return',
    'cancel': 'Cancel order',
    'revert-status': 'Revert status',
    'invoice-pdf': 'Download invoice',
    'cod-pdf': 'Download COD receipt',
    'shipping-label': 'Shipping label',
    'receipt': 'View receipt',
    'generate-invoice': 'Generate invoice',
    'edit-shipment': 'Edit shipping details',
  };

  static List<Map> eligibleBulk(List<Map> orders, String target) =>
      orders.where((o) {
        if (['return_requested', 'returned'].contains(status(o))) return false;
        final raw = o['status'];
        return switch (target) {
          'confirmed' =>
            ['pending', 'pending_confirmation'].contains(raw) &&
                !orderFlag(o['is_unfulfillable']) &&
                status(o) != 'unfulfillable',
          'processing' => raw == 'confirmed',
          'ready_to_ship' => raw == 'processing' && carriers(o).isNotEmpty,
          'dispatched' => raw == 'ready_to_ship',
          'delivered' || 'return' => raw == 'dispatched',
          'cancelled' => [
            'pending',
            'pending_confirmation',
            'confirmed',
            'processing',
            'ready_to_ship',
          ].contains(raw),
          'print' => [
            'processing',
            'ready_to_ship',
            'dispatched',
            'delivered',
          ].contains(status(o)),
          _ => false,
        };
      }).toList();
}

class OrderRegisterFilters {
  List<String> statuses = [...OrderRegisterPolicy.defaultStatuses];
  List<String> payments = [];
  final Map<String, List<String>> choices = {
    for (final key in [
      'product',
      'warehouse',
      'carrier',
      'state',
      'district',
      'taluka',
      'village',
    ])
      key: [],
  };
  String search = '';
  String date = '30d';
  DateTimeRange? customDates;
  DateTimeRange? dispatchDates;
  String? fulfillment;
  String sort = 'id';
  String direction = 'desc';
  int limit = 25;
  OrderRegisterFilters copy() {
    final result = OrderRegisterFilters()
      ..statuses = [...statuses]
      ..payments = [...payments]
      ..search = search
      ..date = date
      ..customDates = customDates
      ..dispatchDates = dispatchDates
      ..fulfillment = fulfillment
      ..sort = sort
      ..direction = direction
      ..limit = limit;
    for (final key in choices.keys) {
      result.choices[key] = [...choices[key]!];
    }
    return result;
  }

  Map<String, dynamic> query({int page = 1, DateTime? now}) {
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    DateTimeRange? range = switch (date) {
      'today' => DateTimeRange(start: today, end: today),
      'yesterday' => DateTimeRange(
        start: today.subtract(const Duration(days: 1)),
        end: today.subtract(const Duration(days: 1)),
      ),
      '7d' => DateTimeRange(
        start: today.subtract(const Duration(days: 7)),
        end: today,
      ),
      '30d' => DateTimeRange(
        start: today.subtract(const Duration(days: 30)),
        end: today,
      ),
      'this_month' => DateTimeRange(
        start: DateTime(today.year, today.month),
        end: today,
      ),
      'prev_month' => DateTimeRange(
        start: DateTime(today.year, today.month - 1),
        end: DateTime(today.year, today.month, 0),
      ),
      'this_year' => DateTimeRange(start: DateTime(today.year), end: today),
      'custom' => customDates,
      _ => null,
    };
    return {
      'status': statuses.isEmpty
          ? '__no_status_selected__'
          : statuses.join(','),
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (payments.isNotEmpty) 'payment_status': payments.join(','),
      if (fulfillment != null) 'fulfillment': fulfillment,
      for (final entry in choices.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value.join(','),
      if (!['all', 'custom'].contains(date)) 'date': date,
      if (range != null) ...{
        'from_date': orderDay(range.start),
        'to_date': orderDay(range.end),
      },
      if (dispatchDates != null) ...{
        'dispatch_from_date': orderDay(dispatchDates!.start),
        'dispatch_to_date': orderDay(dispatchDates!.end),
      },
      'limit': limit,
      'page': page,
      'sort_field': sort,
      'sort_direction': direction,
    };
  }
}
