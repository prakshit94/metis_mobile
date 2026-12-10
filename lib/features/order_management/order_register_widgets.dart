import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../order_entry/order_display.dart';
import '../order_entry/order_record_details.dart';
import 'order_register_policy.dart';
import 'order_trend_chart.dart';

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status, this.label});
  final String status;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final color = OrderRegisterPolicy.color(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withAlpha(32)),
      ),
      child: Text(
        label ?? orderLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class OrderPanel extends StatelessWidget {
  const OrderPanel({
    super.key,
    required this.title,
    required this.child,
    this.icon = Icons.receipt_long_outlined,
  });
  final String title;
  final Widget child;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: AppTheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

class OrderInfo extends StatelessWidget {
  const OrderInfo(this.label, this.value, {super.key, this.color});
  final String label;
  final dynamic value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 3),
        SelectableText(
          orderText(value),
          style: TextStyle(fontWeight: FontWeight.w600, color: color),
        ),
      ],
    ),
  );
}

Map<String, dynamic> registerAddress(Map order, String prefix) {
  final nested = orderMap(order['${prefix}_address']);
  return {
    ...{
      for (final field in [
        'address_line_1',
        'address_line_2',
        'village_name',
        'taluka',
        'district',
        'post_office',
        'city',
        'state',
        'pincode',
      ])
        field: order['${prefix}_$field'],
    },
    ...nested,
  };
}

class OrderProducts extends StatelessWidget {
  const OrderProducts({super.key, required this.order});
  final Map order;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final item in orderRows(order['items']))
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.light,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OrderProductImage(
                    product: orderMap(item['product']),
                    size: 48,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          orderText(
                            orderMap(item['product'])['name'],
                            orderText(item['name'], 'Product'),
                          ),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          orderText(orderMap(item['product'])['sku']),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  Text('Qty ${item['quantity']}'),
                  Text('Unit ${orderMoney(item['unit_price'])}'),
                  Text(
                    'Total ${orderMoney(item['total_amount'])}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Discount ${orderMoney(item['discount_amount'])}',
                    style: const TextStyle(
                      color: AppTheme.success,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Tax ${orderMoney(item['tax_amount'])} (${item['tax_rate'] ?? 0}%)',
                    style: const TextStyle(fontSize: 12),
                  ),
                  if (orderFlag(item['is_gift']))
                    const Text(
                      'Gift',
                      style: TextStyle(color: AppTheme.primary),
                    ),
                  if (orderFlag(item['is_out_of_stock']))
                    Text(
                      'Insufficient stock · Available ${item['available_stock'] ?? 0}',
                      style: const TextStyle(color: AppTheme.danger),
                    ),
                ],
              ),
            ],
          ),
        ),
    ],
  );
}

class OrderRegisterCard extends StatelessWidget {
  const OrderRegisterCard({
    super.key,
    required this.order,
    required this.selected,
    required this.onSelect,
    required this.actions,
    required this.onAction,
    required this.busy,
  });
  final Map<String, dynamic> order;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final List<String> actions;
  final ValueChanged<String> onAction;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final party = orderMap(order['party']);
    final shipment = orderRows(order['shipments']).firstOrNull ?? {};
    final items = orderRows(order['items']);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 32,
                  height: 36,
                  child: Checkbox(
                    value: selected,
                    onChanged: busy ? null : (v) => onSelect(v ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        orderText(order['order_no']),
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        OrderRegisterPolicy.customer(order),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Order actions',
                  enabled: !busy,
                  onSelected: onAction,
                  itemBuilder: (_) => actions
                      .map(
                        (a) => PopupMenuItem(
                          value: a,
                          child: Text(
                            OrderRegisterPolicy.actionLabels[a] ??
                                orderLabel(a),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OrderStatusBadge(
                  status: OrderRegisterPolicy.status(order),
                  label: order['status_label']?.toString(),
                ),
                OrderStatusBadge(
                  status: OrderRegisterPolicy.paymentStatus(order),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              orderMoney(order['net_amount']),
              style: const TextStyle(
                color: AppTheme.dark,
                fontWeight: FontWeight.w800,
                fontSize: 25,
              ),
            ),
            Text(
              '${order['items_count'] ?? items.length} products · ${orderDate(order['order_date'])}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1),
            ),
            if (orderText(party['company_name'], '').isNotEmpty)
              OrderInfo('Business', party['company_name']),
            Wrap(
              spacing: 18,
              runSpacing: 4,
              children: [
                OrderInfo('Phone', party['phone']),
                if (orderText(party['alternatemobile'], '').isNotEmpty)
                  OrderInfo('Alternate phone', party['alternatemobile']),
              ],
            ),
            if (orderText(party['relative_name'], '').isNotEmpty)
              OrderInfo(
                'Relative',
                '${party['relative_name']} · ${orderText(party['relative_phone'])}',
              ),
            OrderInfo(
              'Delivery location',
              [
                orderText(
                  order['shipping_district'],
                  orderText(
                    orderMap(order['shipping_address'])['district'],
                    '',
                  ),
                ),
                orderText(
                  order['shipping_taluka'],
                  orderText(orderMap(order['shipping_address'])['taluka'], ''),
                ),
                orderText(
                  order['shipping_village_name'],
                  orderText(
                    orderMap(order['shipping_address'])['village_name'],
                    '',
                  ),
                ),
              ].where((s) => s.isNotEmpty).join(' · '),
            ),
            Wrap(
              spacing: 18,
              runSpacing: 4,
              children: [
                OrderInfo('Warehouse', orderMap(order['warehouse'])['name']),
                OrderInfo('Office', orderMap(order['office'])['name']),
              ],
            ),
            OrderInfo(
              'Placed by',
              orderMap(order['placed_by'])['name'] ??
                  orderMap(order['creator'])['name'],
            ),
            if (items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${orderText(orderMap(items.first['product'])['name'], 'Product')}${items.length > 1 ? ' +${items.length - 1} more' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (shipment.isNotEmpty)
              OrderInfo(
                'Shipment',
                '${orderText(shipment['carrier_name'])} · ${orderText(shipment['tracking_no'])}',
              ),
            if (order['future_order_date'] != null)
              OrderInfo(
                'Scheduled order',
                orderDate(order['future_order_date']),
                color: AppTheme.warning,
              ),
            if (order['scheduled_confirmation_date'] != null)
              OrderInfo(
                'Confirmation follow-up',
                '${orderDate(order['scheduled_confirmation_date'])} · ${order['confirmation_attempts'] ?? 0} attempts',
                color: AppTheme.warning,
              ),
            if (shipment['next_followup_date'] != null ||
                orderNumber(shipment['delivery_attempts']) > 0)
              OrderInfo(
                'Delivery follow-up',
                '${orderDate(shipment['next_followup_date'])} · ${shipment['delivery_attempts'] ?? 0} attempts\n${orderText(shipment['reschedule_reason'], '')}',
                color: AppTheme.warning,
              ),
            if (busy)
              const Text(
                'Order action in progress…',
                style: TextStyle(color: AppTheme.secondary, fontSize: 12),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => onAction('view'),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('View order details'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrderRegisterDetails extends StatelessWidget {
  const OrderRegisterDetails({super.key, required this.order});
  final Map<String, dynamic> order;
  @override
  Widget build(BuildContext context) {
    final invoice = orderMap(order['invoice']);
    final total = orderNumber(invoice['net_amount'] ?? order['net_amount']);
    final paid = OrderRegisterPolicy.paid(order);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderPanel(
          title: 'Order value',
          icon: Icons.account_balance_wallet_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                orderMoney(order['net_amount']),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                ),
              ),
              Wrap(
                spacing: 24,
                runSpacing: 10,
                children: [
                  OrderInfo('Subtotal', orderMoney(order['total_amount'])),
                  OrderInfo('Tax', orderMoney(order['tax_amount'])),
                  OrderInfo(
                    'Discount',
                    orderMoney(order['discount_amount']),
                    color: AppTheme.success,
                  ),
                  OrderInfo(
                    'Wallet used',
                    orderMoney(order['wallet_amount_used']),
                  ),
                  OrderInfo(
                    'Cashback',
                    orderMoney(order['cashback_earned']),
                    color: AppTheme.info,
                  ),
                ],
              ),
              if (invoice.isNotEmpty)
                Wrap(
                  spacing: 24,
                  children: [
                    OrderInfo(
                      'Invoice paid',
                      orderMoney(paid),
                      color: AppTheme.success,
                    ),
                    OrderInfo(
                      'Invoice due',
                      orderMoney((total - paid).clamp(0, double.infinity)),
                      color: AppTheme.warning,
                    ),
                  ],
                ),
              OrderStatusBadge(
                status: OrderRegisterPolicy.paymentStatus(order),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OrderPanel(
          title: 'Products',
          icon: Icons.inventory_2_outlined,
          child: OrderProducts(order: order),
        ),
        const SizedBox(height: 16),
        OrderPanel(
          title: 'Customer & fulfillment',
          icon: Icons.person_outline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OrderInfo('Customer', OrderRegisterPolicy.customer(order)),
              for (final entry in const {
                'company_name': 'Business',
                'email': 'Email',
                'phone': 'Phone',
                'alternatemobile': 'Alternate phone',
                'relative_name': 'Relative',
                'relative_phone': 'Relative phone',
                'pan_no': 'PAN',
                'gst_no': 'GSTIN',
              }.entries)
                if (orderMap(order['party'])[entry.key] != null)
                  OrderInfo(entry.value, orderMap(order['party'])[entry.key]),
              const Divider(),
              OrderInfo(
                'Shipping address',
                fullOrderAddress(registerAddress(order, 'shipping')),
              ),
              OrderInfo(
                'Billing address',
                fullOrderAddress(registerAddress(order, 'billing')),
              ),
              OrderInfo('Warehouse', orderMap(order['warehouse'])['name']),
              OrderInfo('Office', orderMap(order['office'])['name']),
              OrderInfo(
                'Placed by',
                orderMap(order['placed_by'])['name'] ??
                    orderMap(order['creator'])['name'],
              ),
              if (orderMap(order['placed_by'])['source'] != null)
                OrderInfo(
                  'Order source',
                  orderMap(order['placed_by'])['source'],
                ),
              OrderInfo('Updated by', orderMap(order['updater'])['name']),
              if (orderMap(order['warehouse'])['company_name'] != null)
                OrderInfo(
                  'Warehouse company',
                  orderMap(order['warehouse'])['company_name'],
                ),
              if (orderMap(order['warehouse'])['phone'] != null)
                OrderInfo(
                  'Warehouse phone',
                  orderMap(order['warehouse'])['phone'],
                ),
              if (orderMap(order['warehouse'])['gstin'] != null)
                OrderInfo(
                  'Warehouse GSTIN',
                  orderMap(order['warehouse'])['gstin'],
                ),
              OrderInfo(
                'Warehouse address',
                fullOrderAddress(orderMap(order['warehouse'])),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (orderRows(order['shipments']).isNotEmpty) ...[
          OrderPanel(
            title: 'Shipping & tracking',
            icon: Icons.local_shipping_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final shipment in orderRows(order['shipments'])) ...[
                  OrderInfo('Shipment', shipment['shipment_no']),
                  OrderInfo('Carrier', shipment['carrier_name']),
                  OrderInfo('Tracking number', shipment['tracking_no']),
                  OrderInfo(
                    'Shipment status',
                    orderLabel(orderText(shipment['status'], 'unknown')),
                  ),
                  for (final key in [
                    'shipped_at',
                    'delivered_at',
                    'next_followup_date',
                  ])
                    if (shipment[key] != null)
                      OrderInfo(orderLabel(key), orderDate(shipment[key])),
                  if (shipment['delivery_attempts'] != null)
                    OrderInfo(
                      'Delivery attempts',
                      shipment['delivery_attempts'],
                    ),
                  if (shipment['delivered_by'] != null)
                    OrderInfo('Delivered by', shipment['delivered_by']),
                  if (shipment['reschedule_reason'] != null)
                    OrderInfo(
                      'Follow-up reason',
                      shipment['reschedule_reason'],
                    ),
                  for (final event in orderRows(shipment['events']))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            orderText(event['event_name']),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            orderDate(
                              event['occurred_at'] ?? event['created_at'],
                            ),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (event['location'] != null)
                            Text('${event['location']}'),
                          if (event['description'] != null)
                            Text('${event['description']}'),
                          if (event['reschedule_reason'] != null)
                            Text('${event['reschedule_reason']}'),
                        ],
                      ),
                    ),
                  const Divider(),
                ],
                Text(
                  'Available delivery services',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (OrderRegisterPolicy.carriers(order).isEmpty)
                  const Text('No active service is mapped to this village.'),
                for (final service in OrderRegisterPolicy.carriers(order)) ...[
                  OrderInfo(
                    '${service['name']}',
                    'Priority ${orderMap(service['pivot'])['priority'] ?? 0}',
                  ),
                  for (final provider in orderRows(service['providers']))
                    OrderInfo(
                      'Provider',
                      '${provider['name']} · ${orderText(provider['phone'])}',
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (orderRows(order['status_logs']).isNotEmpty) ...[
          OrderPanel(
            title: 'Status history',
            icon: Icons.history_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final log in orderRows(order['status_logs']))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OrderStatusBadge(
                          status: orderText(log['status'], 'unknown'),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${orderText(orderMap(log['user'])['name'], 'Staff')} · ${orderDate(log['created_at'])}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (log['notes'] != null)
                          SelectableText('${log['notes']}'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        OrderPanel(
          title: 'Order activity & documents',
          icon: Icons.history_outlined,
          child: OrderRecordDetails(
            record: {
              ...order,
              'items': <Map>[],
              'status_logs': <Map>[],
              'shipments': <Map>[],
            },
          ),
        ),
      ],
    );
  }
}

class OrderRegisterAnalytics extends StatelessWidget {
  const OrderRegisterAnalytics({
    super.key,
    required this.metadata,
    required this.onStatus,
  });
  final Map<String, dynamic> metadata;
  final ValueChanged<String> onStatus;
  @override
  Widget build(BuildContext context) {
    final stats = orderMap(metadata['stats']);
    final allowed =
        (metadata['allowed_filter_statuses'] as List? ??
                OrderRegisterPolicy.statuses)
            .map((s) => '$s');
    return Column(
      children: [
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 8),
          title: const Text('Order analytics'),
          subtitle: const Text('Filtered totals and permitted 7-day activity'),
          children: [
            OrderPanel(
              title: 'Filtered order totals',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 24,
                    children: [
                      OrderInfo('Orders', stats['total']),
                      OrderInfo(
                        'Order value',
                        orderMoney(stats['total_amount']),
                      ),
                    ],
                  ),
                  for (final status in allowed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(orderLabel(status)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(orderMoney(stats['${status}_amount'])),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: orderNumber(stats['total']) > 0
                                ? (orderNumber(stats[status]) /
                                          orderNumber(stats['total']))
                                      .clamp(0, 1)
                                : 0,
                            minHeight: 5,
                            color: OrderRegisterPolicy.color(status),
                            backgroundColor: AppTheme.light,
                          ),
                        ],
                      ),
                      trailing: Text(
                        '${stats[status] ?? 0}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onTap: () => onStatus(status),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OrderPanel(
              title: 'Seven-day activity',
              child: Column(
                children: [
                  OrderTrendChart(points: orderRows(metadata['trends'])),
                  const SizedBox(height: 12),
                  for (final point in orderRows(metadata['trends']))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(orderText(point['date'])),
                      subtitle: Text('${point['orders'] ?? 0} orders'),
                      trailing: Text(orderMoney(point['revenue'])),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 8),
          title: const Text('Warehouse operations'),
          subtitle: const Text('Filtered order counts and values by warehouse'),
          children: [OrderWarehouseOperations(metadata: metadata)],
        ),
      ],
    );
  }
}

class OrderWarehouseOperations extends StatefulWidget {
  const OrderWarehouseOperations({super.key, required this.metadata});
  final Map<String, dynamic> metadata;
  @override
  State<OrderWarehouseOperations> createState() =>
      _OrderWarehouseOperationsState();
}

class _OrderWarehouseOperationsState extends State<OrderWarehouseOperations> {
  String selected = 'all';
  @override
  Widget build(BuildContext context) {
    final rows = orderRows(widget.metadata['warehouseStats']);
    final options = <String, String>{
      'all': 'All warehouses',
      for (final row in orderRows(widget.metadata['warehouses']))
        '${row['id']}': orderText(row['name']),
      for (final row in rows) '${row['warehouse_id']}': orderText(row['name']),
    };
    final value = options.containsKey(selected) ? selected : 'all';
    final visible = rows.where(
      (row) => value == 'all' || '${row['warehouse_id']}' == value,
    );
    final statuses =
        (widget.metadata['allowed_filter_statuses'] as List? ??
                OrderRegisterPolicy.statuses)
            .map((s) => '$s');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey(value),
          initialValue: value,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Warehouse visibility'),
          items: options.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => selected = v);
          },
        ),
        const SizedBox(height: 12),
        const Text(
          'Counts and values follow the current filters. Return requests can overlap other statuses.',
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No orders match this warehouse selection.'),
          ),
        for (final row in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OrderPanel(
              title: orderText(row['name']),
              icon: Icons.warehouse_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrderInfo(
                    'Total',
                    '${row['total']} orders · ${orderMoney(row['total_amount'])}',
                  ),
                  OrderInfo(
                    'Delivery rate',
                    '${orderNumber(row['total']) <= 0 ? 0 : (orderNumber(row['delivered']) / orderNumber(row['total']) * 100).round()}%',
                  ),
                  LinearProgressIndicator(
                    value: orderNumber(row['total']) <= 0
                        ? 0
                        : (orderNumber(row['delivered']) /
                                  orderNumber(row['total']))
                              .clamp(0, 1),
                    color: AppTheme.success,
                    backgroundColor: AppTheme.light,
                  ),
                  const SizedBox(height: 12),
                  for (final status in statuses)
                    OrderInfo(
                      orderLabel(status),
                      '${row[status] ?? 0} · ${orderMoney(row['${status}_amount'])}',
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
