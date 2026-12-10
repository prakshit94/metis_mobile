import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import 'order_register_policy.dart';
import 'order_register_widgets.dart';
import '../order_entry/order_display.dart';
import '../../theme/app_theme.dart';

/// Collects the existing web payload; all transitions remain server validated.
class OrderActionForm extends StatefulWidget {
  const OrderActionForm({
    super.key,
    required this.action,
    required this.order,
    required this.metadata,
    this.userName = '',
  });
  final String action;
  final Map<String, dynamic> order;
  final Map<String, dynamic> metadata;
  final String userName;
  @override
  State<OrderActionForm> createState() => _OrderActionFormState();
}

class _OrderActionFormState extends State<OrderActionForm> {
  final form = GlobalKey<FormState>();
  final notes = TextEditingController();
  late final deliveredBy = TextEditingController(text: widget.userName);
  late final tracking = TextEditingController(
    text: widget.action == 'edit-shipment'
        ? orderText(
            orderRows(widget.order['shipments']).firstOrNull?['tracking_no'],
            '',
          )
        : '',
  );
  bool schedule = false;
  DateTime? scheduled;
  String? reason;
  String? carrier;
  String? provider;
  String? error;
  final quantities = <String, TextEditingController>{};
  late final List<Map<String, dynamic>> products = groupedItems();
  bool get shipping => ['ship', 'edit-shipment'].contains(widget.action);
  bool get returns => widget.action == 'return';
  bool get canSchedule => ['confirm', 'deliver'].contains(widget.action);
  String get title =>
      OrderRegisterPolicy.actionLabels[widget.action] ??
      orderLabel(widget.action);
  List<Map<String, dynamic>> groupedItems() {
    final grouped = <String, Map<String, dynamic>>{};
    for (final item in orderRows(widget.order['items'])) {
      final id = '${item['product_id']}';
      final row = grouped.putIfAbsent(
        id,
        () => {
          'product_id': item['product_id'],
          'name':
              orderMap(item['product'])['name'] ??
              item['name'] ??
              'Product #$id',
          'quantity': 0.0,
        },
      );
      row['quantity'] =
          orderNumber(row['quantity']) + orderNumber(item['quantity']);
    }
    for (final e in grouped.entries) {
      quantities[e.key] = TextEditingController(
        text: orderNumber(e.value['quantity']).toString(),
      );
    }
    return grouped.values.toList();
  }

  List<String> get carriers => widget.action == 'ship'
      ? OrderRegisterPolicy.carriers(widget.order)
            .map((s) => '${s['name']}')
            .toList()
      : (widget.metadata['carriers'] as List? ?? []).map((s) => '$s').toList();
  List<Map<String, dynamic>> get providers =>
      orderRows(orderMap(widget.metadata['carrierProvidersMap'])[carrier]);
  List<Map<String, dynamic>> get reasons {
    final key = widget.action == 'cancel'
        ? 'cancel'
        : returns || widget.action == 'return-bulk'
        ? 'return'
        : widget.action == 'deliver'
        ? 'delivery_failure'
        : 'reschedule';
    return orderRows(orderMap(widget.metadata['reasons'])[key]);
  }

  @override
  void initState() {
    super.initState();
    if (returns) products;
    if (shipping) {
      final old = orderRows(widget.order['shipments']).firstOrNull;
      final saved = widget.action == 'edit-shipment'
          ? (old?['carrier_name'])?.toString()
          : null;
      carrier = carriers.contains(saved) ? saved : carriers.firstOrNull;
      provider = old?['service_provider_id']?.toString();
      if (!providers.any((p) => '${p['id']}' == provider)) {
        provider = providers.firstOrNull?['id']?.toString();
      }
    }
  }

  @override
  void dispose() {
    notes.dispose();
    tracking.dispose();
    deliveredBy.dispose();
    for (final c in quantities.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> pickSchedule() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: scheduled ?? today,
      firstDate: today,
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: scheduled == null
          ? TimeOfDay.now()
          : TimeOfDay.fromDateTime(scheduled!),
    );
    if (time != null && mounted) {
      setState(
        () => scheduled = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    final now = DateTime.now();
    final minute = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    if (schedule && (scheduled == null || scheduled!.isBefore(minute))) {
      setState(() => error = 'Choose a future follow-up date and time.');
      return;
    }
    if (returns) {
      for (final product in products) {
        final value = double.tryParse(
          quantities['${product['product_id']}']!.text,
        );
        if (value == null ||
            !value.isFinite ||
            value < 0 ||
            value > orderNumber(product['quantity'])) {
          setState(
            () => error =
                'Enter a quantity from 0 to ${product['quantity']} for ${product['name']}.',
          );
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(error!)));
          return;
        }
      }
    }
    final items = returns
        ? products
              .where(
                (p) => orderNumber(quantities['${p['product_id']}']!.text) > 0,
              )
              .map(
                (p) => {
                  'product_id': p['product_id'],
                  'requested_qty': orderNumber(
                    quantities['${p['product_id']}']!.text,
                  ),
                },
              )
              .toList()
        : null;
    if (returns && items!.isEmpty) {
      setState(() => error = 'Choose at least one product quantity to return.');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      if (canSchedule) 'action': schedule ? 'schedule' : 'now',
      if (schedule) 'scheduled_date': scheduled!.toIso8601String(),
      if (reason != null) 'reason': reason,
      if (widget.action == 'deliver' && !schedule)
        'delivered_by': deliveredBy.text.trim(),
      if (shipping) ...{
        'carrier_name': carrier,
        'tracking_no': tracking.text.trim(),
        'service_provider_id': provider == null ? null : int.parse(provider!),
      },
      if (items != null) ...{'order_id': widget.order['id'], 'items': items},
      if (widget.action == 'revert-status')
        'status': OrderRegisterPolicy.revertTarget(widget.order),
      'notes': notes.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: shipping && carriers.isEmpty ? null : submit,
          child: Text(schedule ? 'Save follow-up' : title),
        ),
      ),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    orderText(widget.order['order_no'], 'Selected orders'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(OrderRegisterPolicy.customer(widget.order)),
                  if (widget.order['net_amount'] != null)
                    Text(orderMoney(widget.order['net_amount'])),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (widget.action == 'confirm') ...[
            OrderPanel(
              title: 'Review products & pricing',
              icon: Icons.inventory_2_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrderProducts(order: widget.order),
                  Wrap(
                    spacing: 18,
                    runSpacing: 8,
                    children: [
                      OrderInfo(
                        'Subtotal',
                        orderMoney(widget.order['total_amount']),
                      ),
                      OrderInfo(
                        'Discount',
                        orderMoney(widget.order['discount_amount']),
                        color: AppTheme.success,
                      ),
                      OrderInfo('Tax', orderMoney(widget.order['tax_amount'])),
                      OrderInfo(
                        'Wallet used',
                        orderMoney(widget.order['wallet_amount_used']),
                      ),
                      OrderInfo(
                        'Cashback',
                        orderMoney(widget.order['cashback_earned']),
                        color: AppTheme.info,
                      ),
                    ],
                  ),
                  OrderInfo(
                    'Order total',
                    orderMoney(widget.order['net_amount']),
                    color: AppTheme.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (widget.action == 'confirm' || shipping) ...[
            OrderPanel(
              title: 'Delivery details',
              icon: Icons.local_shipping_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrderInfo(
                    'Warehouse',
                    orderMap(widget.order['warehouse'])['name'],
                  ),
                  OrderInfo(
                    'Shipping address',
                    fullOrderAddress(registerAddress(widget.order, 'shipping')),
                  ),
                  if (widget.action == 'confirm')
                    OrderInfo(
                      'Billing address',
                      fullOrderAddress(
                        registerAddress(widget.order, 'billing'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (canSchedule)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                widget.action == 'confirm'
                    ? 'Schedule confirmation'
                    : 'Schedule another delivery attempt',
              ),
              subtitle: const Text(
                'Keep the order in its current workflow until the follow-up.',
              ),
              value: schedule,
              onChanged: (v) => setState(() {
                schedule = v;
                reason = null;
              }),
            ),
          if (schedule) ...[
            OutlinedButton.icon(
              onPressed: pickSchedule,
              icon: const Icon(Icons.event),
              label: Text(
                scheduled == null
                    ? 'Choose follow-up date & time'
                    : orderDate(scheduled),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (schedule ||
              ['cancel', 'return', 'return-bulk'].contains(widget.action)) ...[
            if (reasons.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'No active reasons are configured. Ask your administrator to configure a reason before continuing.',
                ),
              ),
            DropdownButtonFormField<String>(
              key: ValueKey('${widget.action}-$schedule'),
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Reason *'),
              items: reasons
                  .map((r) => orderText(r['reason'], orderText(r['name'], '')))
                  .where((s) => s.isNotEmpty)
                  .toSet()
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => reason = v,
              validator: (v) => v == null ? 'Select a reason' : null,
            ),
            const SizedBox(height: 16),
          ],
          if (widget.action == 'revert-status')
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Move this order back to ${orderLabel(OrderRegisterPolicy.revertTarget(widget.order) ?? 'unknown')}. Stock reservations and shipments will be adjusted for this previous status.',
              ),
            ),
          if (widget.action == 'deliver' && !schedule) ...[
            TextFormField(
              controller: deliveredBy,
              decoration: const InputDecoration(labelText: 'Delivered by'),
              maxLength: 255,
            ),
            const SizedBox(height: 16),
          ],
          if (shipping) ...[
            if (carriers.isEmpty)
              const Text(
                'No active carrier is mapped to this delivery village. Configure the service mapping before marking this order ready to ship.',
              ),
            DropdownButtonFormField<String>(
              initialValue: carrier,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Carrier *'),
              items: carriers
                  .toSet()
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => setState(() {
                carrier = v;
                provider = providers.firstOrNull?['id']?.toString();
              }),
              validator: (v) => v == null ? 'Select a mapped carrier' : null,
            ),
            const SizedBox(height: 16),
            if (providers.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                key: ValueKey('provider-$carrier-$provider'),
                initialValue: provider,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Service provider',
                ),
                items: providers
                    .map(
                      (p) => DropdownMenuItem(
                        value: '${p['id']}',
                        child: Text(
                          '${p['name']} · Priority ${p['priority'] ?? '—'}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => provider = v,
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: tracking,
              maxLength: 255,
              decoration: InputDecoration(
                labelText: 'Tracking number',
                helperText: carrier?.toLowerCase() == 'india post'
                    ? 'Leave blank to book through India Post automatically.'
                    : 'Optional',
              ),
            ),
          ],
          if (shipping && carrier?.toLowerCase() != 'india post')
            TextButton.icon(
              onPressed: () => setState(
                () => tracking.text =
                    'TRK-${const Uuid().v4().replaceAll('-', '').substring(0, 10).toUpperCase()}',
              ),
              icon: const Icon(Icons.auto_fix_high_outlined),
              label: const Text('Generate manual reference'),
            ),
          if (returns) ...[
            Text(
              'Select return quantities',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'Use 0 for items you do not want to return. Previously requested quantities reduce what can still be returned.',
            ),
            const SizedBox(height: 16),
            for (final product in products)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextFormField(
                  controller: quantities['${product['product_id']}'],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '${product['name']}',
                    helperText: 'Ordered: ${product['quantity']}',
                  ),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return n == null ||
                            !n.isFinite ||
                            n < 0 ||
                            n > orderNumber(product['quantity'])
                        ? 'Enter a quantity from 0 to ${product['quantity']}'
                        : null;
                  },
                ),
              ),
          ],
          TextFormField(
            controller: notes,
            maxLines: 3,
            maxLength: 3000,
            decoration: const InputDecoration(
              labelText: 'Notes',
              alignLabelWithHint: true,
            ),
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}
