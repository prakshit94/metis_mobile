import '../components/workspace/workspace_body.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart' show CartItem, CartProvider;

class OrderReviewScreen extends StatefulWidget {
  final Map<String, dynamic> customer;
  final Map<String, dynamic> address;
  final Map<String, dynamic> warehouse;
  final Map<String, dynamic> quote;
  final Future<Map<String, dynamic>> Function() onPlaceOrder;

  const OrderReviewScreen({
    super.key,
    required this.customer,
    required this.address,
    required this.warehouse,
    required this.quote,
    required this.onPlaceOrder,
  });

  @override
  State<OrderReviewScreen> createState() => _OrderReviewScreenState();
}

class _OrderReviewScreenState extends State<OrderReviewScreen> {
  bool _isSubmitting = false;
  Map<String, dynamic>? _createdOrder;
  late final List<CartItem> _items;
  late final double _subtotal;
  late final double _grossSubtotal;
  late final double _productDiscount;
  late final double _bogoDiscount;
  late final double _orderDiscount;
  late final double _couponDiscount;
  late final double _tax;
  late final double _total;
  late final int _quantity;
  late final Map<String, Map<String, dynamic>> _quotedItems;

  static const _lifecycle = <(String, String)>[
    ('future_order', 'Future order scheduled'),
    ('pending', 'Order received'),
    ('pending_confirmation', 'Awaiting confirmation'),
    ('confirmed', 'Confirmed'),
    ('processing', 'Processing'),
    ('ready_to_ship', 'Ready to ship'),
    ('dispatched', 'Dispatched'),
    ('delivery_attempted', 'Delivery attempted'),
    ('delivered', 'Delivered'),
    ('return_requested', 'Return requested'),
    ('returned', 'Returned'),
  ];

  @override
  void initState() {
    super.initState();
    final cart = context.read<CartProvider>();
    _items = cart.items.values
        .map((item) => CartItem(product: item.product, quantity: item.quantity))
        .toList(growable: false);
    _quantity = cart.totalQuantity;
    final quoteItems = widget.quote['items'];
    _quotedItems = {
      if (quoteItems is List)
        for (final rawItem in quoteItems.whereType<Map>())
          rawItem['product_id'].toString(): Map<String, dynamic>.from(rawItem),
    };
    double amount(String key, double fallback) =>
        (widget.quote[key] as num?)?.toDouble() ?? fallback;
    _subtotal = amount('subtotal', cart.subtotal);
    _grossSubtotal = _items.fold<double>(0, (sum, item) {
      final quoteItem = _quotedItems[item.product.id];
      final unitPrice =
          (quoteItem?['unit_price'] as num?)?.toDouble() ?? item.unitPrice;
      return sum + unitPrice * item.quantity;
    });
    _productDiscount = _quotedItems.values.fold<double>(
      0,
      (sum, item) => sum + ((item['discount_amount'] as num?)?.toDouble() ?? 0),
    );
    _bogoDiscount = amount('bogo_discount', 0);
    _orderDiscount = amount('order_discount_amount', 0);
    _couponDiscount = amount('coupon_discount', 0);
    _tax = amount('tax_amount', cart.totalTax);
    _total = amount('grand_total', cart.totalAmount);
  }

  dynamic _firstValue(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) return value;
    }
    return null;
  }

  String _display(dynamic value) {
    if (value == null || value.toString().trim().isEmpty) return '—';
    if (value is List) {
      final parts = value
          .map((entry) => entry?.toString().trim() ?? '')
          .where((entry) => entry.isNotEmpty);
      return parts.isEmpty ? '—' : parts.join(', ');
    }
    if (value is Map) {
      return _display(value['name'] ?? value['label'] ?? value['village_name']);
    }
    return value.toString().trim();
  }

  Widget _customerDetail(String label, dynamic value) =>
      _DetailRow(label: label, value: _display(value));

  Widget _addressDetail(
    String label,
    List<String> addressKeys, {
    List<String> villageKeys = const [],
  }) {
    final village = widget.address['village'];
    final value =
        _firstValue(widget.address, addressKeys) ??
        (village is Map
            ? _firstValue(Map<String, dynamic>.from(village), villageKeys)
            : null);
    return _DetailRow(label: label, value: _display(value));
  }

  Future<void> _submitOrder() async {
    if (_isSubmitting) return;
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your cart is empty. Add products first.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final response = await widget.onPlaceOrder();
      final order = response['order'];
      if (!mounted) return;
      setState(() {
        _createdOrder = order is Map
            ? Map<String, dynamic>.from(order)
            : response;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not place order: ${error.toString().replaceFirst('Bad state: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_createdOrder != null) return _buildSuccessScreen(context);
    final customer = widget.customer;
    final firstName =
        [customer['firstname'], customer['middlename'], customer['lastname']]
            .where((part) => part != null && part.toString().trim().isNotEmpty)
            .join(' ');
    final landArea = customer['land_area'] == null
        ? null
        : '${customer['land_area']} ${customer['land_unit'] ?? ''}'.trim();

    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        appBar: AppBar(title: const Text('Review Order')),
        body: WorkspaceBody(
          maxWidth: 960,
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const _CheckoutProgress(),
                      const SizedBox(height: 12),
                      _ReviewSection(
                        title: 'Customer',
                        icon: Icons.person_outline,
                        child: Column(
                          children: [
                            _customerDetail('Full Name', firstName),
                            _customerDetail(
                              'Customer Code',
                              customer['party_code'] ??
                                  customer['customer_code'],
                            ),
                            _customerDetail('Category', customer['category']),
                            _customerDetail(
                              'Primary Mobile',
                              customer['phone'] ?? customer['primary_mobile'],
                            ),
                            _customerDetail(
                              'Secondary Mobile',
                              customer['alternatemobile'] ??
                                  customer['alternate_mobile'] ??
                                  customer['secondary_phone'],
                            ),
                            _customerDetail('Email', customer['email']),
                            _customerDetail(
                              'Relative Name',
                              customer['relative_name'],
                            ),
                            _customerDetail(
                              'Relative Mobile',
                              customer['relative_phone'],
                            ),
                            _customerDetail(
                              'Company',
                              customer['company_name'],
                            ),
                            _customerDetail('GST Number', customer['gst_no']),
                            _customerDetail('PAN Number', customer['pan_no']),
                            _customerDetail('Tax Number', customer['tax_no']),
                            _customerDetail(
                              'Aadhaar Last 4',
                              customer['aadhaar_last4'],
                            ),
                            _customerDetail(
                              'KYC Status',
                              customer['kyc_completed'] == true ||
                                      customer['kyc_completed'] == 1
                                  ? 'Completed'
                                  : 'Not completed',
                            ),
                            _customerDetail(
                              'Customer Status',
                              customer['status'],
                            ),
                            _customerDetail(
                              'Referral Code',
                              customer['referral_code'],
                            ),
                            _customerDetail(
                              'Referred By',
                              customer['referred_by'],
                            ),
                            _customerDetail('Source', customer['source']),
                            _customerDetail(
                              'KYC Verified At',
                              customer['kyc_verified_at'],
                            ),
                            _customerDetail('Land Area', landArea),
                            _customerDetail('Crops', customer['crops']),
                            _customerDetail(
                              'Irrigation Types',
                              customer['irrigation_types'] ??
                                  customer['irrigation_type'],
                            ),
                            _customerDetail(
                              'Credit Limit',
                              customer['credit_limit'],
                            ),
                            _customerDetail(
                              'Credit Days',
                              customer['credit_days'],
                            ),
                            _customerDetail(
                              'Credit Valid Until',
                              customer['credit_valid_till'],
                            ),
                            _customerDetail(
                              'Outstanding Balance',
                              customer['outstanding_balance'],
                            ),
                            _customerDetail(
                              'Wallet Balance',
                              customer['wallet_balance'],
                            ),
                            _customerDetail(
                              'Orders Count',
                              customer['orders_count'],
                            ),
                            _customerDetail(
                              'First Purchase At',
                              customer['first_purchase_at'],
                            ),
                            _customerDetail(
                              'Last Purchase At',
                              customer['last_purchase_at'],
                            ),
                            _customerDetail(
                              'Blacklisted',
                              customer['is_blacklisted'] == null
                                  ? null
                                  : (customer['is_blacklisted'] == true ||
                                            customer['is_blacklisted'] == 1
                                        ? 'Yes'
                                        : 'No'),
                            ),
                            _customerDetail('Tags', customer['tags']),
                            _customerDetail(
                              'Internal Notes',
                              customer['internal_notes'],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ReviewSection(
                        title: 'Delivery Address',
                        icon: Icons.location_on_outlined,
                        child: Column(
                          children: [
                            _addressDetail('Address Label', ['label']),
                            _addressDetail('Address Line 1', [
                              'address_line_1',
                            ]),
                            _addressDetail('Address Line 2', [
                              'address_line_2',
                            ]),
                            _addressDetail(
                              'Village',
                              ['village_name'],
                              villageKeys: ['village_name', 'name'],
                            ),
                            _addressDetail(
                              'Post Office',
                              ['post_so_name', 'post_office'],
                              villageKeys: ['post_so_name', 'post_office'],
                            ),
                            _addressDetail(
                              'Taluka',
                              ['taluka_name', 'taluka'],
                              villageKeys: ['taluka_name', 'taluka'],
                            ),
                            _addressDetail(
                              'District',
                              ['district_name', 'district'],
                              villageKeys: ['district_name', 'district'],
                            ),
                            _addressDetail('City / Locality', ['city']),
                            _addressDetail(
                              'State',
                              ['state_name', 'state'],
                              villageKeys: ['state_name', 'state'],
                            ),
                            _addressDetail(
                              'PIN Code',
                              ['pincode', 'pin_code'],
                              villageKeys: ['pincode', 'pin_code'],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ReviewSection(
                        title: 'Warehouse',
                        icon: Icons.warehouse_outlined,
                        child: Text(
                          widget.warehouse['name']?.toString() ??
                              'Selected warehouse',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Items ($_quantity)',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      ..._items.map((item) {
                        final quoteItem = _quotedItems[item.product.id];
                        final unitPrice =
                            (quoteItem?['unit_price'] as num?)?.toDouble() ??
                            item.unitPrice;
                        final lineDiscount =
                            (quoteItem?['discount_amount'] as num?)
                                ?.toDouble() ??
                            item.totalDiscount;
                        final lineTax =
                            (quoteItem?['tax_amount'] as num?)?.toDouble() ??
                            item.totalTax;
                        final lineTotal =
                            (quoteItem?['total_amount'] as num?)?.toDouble() ??
                            item.subtotal - item.totalDiscount;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                item.product.imageUrl,
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Icon(Icons.inventory_2_outlined),
                                ),
                              ),
                            ),
                            title: Text(
                              item.product.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${item.quantity} × ₹${unitPrice.toStringAsFixed(2)} · '
                              'Product discount ₹${lineDiscount.toStringAsFixed(2)} · '
                              'Tax ₹${lineTax.toStringAsFixed(2)}',
                            ),
                            trailing: Text(
                              '₹${lineTotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      _ReviewSection(
                        title: 'Price Summary',
                        icon: Icons.receipt_long_outlined,
                        child: Column(
                          children: [
                            _AmountRow(
                              label: 'Gross item value',
                              amount: _grossSubtotal,
                            ),
                            _AmountRow(
                              label: 'Product discounts',
                              amount: -_productDiscount,
                            ),
                            _AmountRow(label: 'Subtotal', amount: _subtotal),
                            _AmountRow(
                              label: 'BOGO discounts',
                              amount: -_bogoDiscount,
                            ),
                            _AmountRow(
                              label: 'Order offer',
                              amount: -_orderDiscount,
                            ),
                            _AmountRow(
                              label: 'Coupon discount',
                              amount: -_couponDiscount,
                            ),
                            if (widget.quote['coupon_code'] != null)
                              _DetailRow(
                                label: 'Coupon code',
                                value: _display(widget.quote['coupon_code']),
                              ),
                            if (widget.quote['order_offer_name'] != null)
                              _DetailRow(
                                label: 'Order offer',
                                value: _display(
                                  widget.quote['order_offer_name'],
                                ),
                              ),
                            _AmountRow(label: 'Tax', amount: _tax),
                            const Divider(height: 20),
                            _AmountRow(
                              label: 'Total',
                              amount: _total,
                              emphasize: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _isSubmitting || _items.isEmpty
                          ? null
                          : _submitOrder,
                      icon: _isSubmitting
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        _isSubmitting ? 'Placing order…' : 'Place Order',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessScreen(BuildContext context) {
    final order = _createdOrder!;
    final status = (order['lifecycle_status'] ?? order['status'] ?? 'pending')
        .toString()
        .toLowerCase();
    final orderNo =
        order['order_no']?.toString() ??
        (order['id'] == null ? 'Order created' : 'Order #${order['id']}');
    final terminal = status == 'cancelled';
    final currentIndex = _lifecycle.indexWhere((step) => step.$1 == status);

    return Scaffold(
      appBar: AppBar(title: const Text('Order Confirmation')),
      body: WorkspaceBody(
        maxWidth: 960,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 42,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Order placed successfully',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                orderNo,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 20),
              _ReviewSection(
                title: 'Order lifecycle',
                icon: Icons.route_outlined,
                child: terminal
                    ? _DetailRow(
                        label: 'Current status',
                        value: _display(status),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < _lifecycle.length; i++)
                            _LifecycleStep(
                              title: _lifecycle[i].$2,
                              isComplete:
                                  currentIndex >= i && currentIndex >= 0,
                              isCurrent: currentIndex == i,
                              isLast: i == _lifecycle.length - 1,
                              timestamp: order['${_lifecycle[i].$1}_at'],
                            ),
                          if (currentIndex < 0)
                            _DetailRow(
                              label: 'Current status',
                              value: _display(order['status_label'] ?? status),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              _ReviewSection(
                title: 'Order summary',
                icon: Icons.receipt_long_outlined,
                child: Column(
                  children: [
                    _DetailRow(
                      label: 'Customer',
                      value: _customerName(widget.customer),
                    ),
                    _DetailRow(label: 'Items', value: '$_quantity'),
                    _AmountRow(
                      label: 'Order total',
                      amount:
                          double.tryParse(
                            order['net_amount']?.toString() ?? '',
                          ) ??
                          _total,
                      emphasize: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(true),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('View Orders'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _customerName(Map<String, dynamic> customer) {
    final name =
        [customer['firstname'], customer['middlename'], customer['lastname']]
            .where((part) => part != null && part.toString().trim().isNotEmpty)
            .join(' ');
    return name.isEmpty ? 'Customer' : name;
  }
}

class _ReviewSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _ReviewSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _CheckoutProgress extends StatelessWidget {
  const _CheckoutProgress();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final outline = Theme.of(context).colorScheme.outlineVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _CheckoutStep(label: 'Cart', number: '1', complete: true),
            Expanded(child: Divider(color: primary, thickness: 2)),
            _CheckoutStep(label: 'Review', number: '2', active: true),
            Expanded(child: Divider(color: outline, thickness: 2)),
            const _CheckoutStep(label: 'Place order', number: '3'),
          ],
        ),
      ),
    );
  }
}

class _CheckoutStep extends StatelessWidget {
  final String label;
  final String number;
  final bool active;
  final bool complete;

  const _CheckoutStep({
    required this.label,
    required this.number,
    this.active = false,
    this.complete = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = active || complete
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: color,
          child: complete
              ? const Icon(Icons.check, size: 16, color: Colors.white)
              : Text(
                  number,
                  style: TextStyle(
                    color: active
                        ? Colors.white
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active
                ? color
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecycleStep extends StatelessWidget {
  final String title;
  final bool isComplete;
  final bool isCurrent;
  final bool isLast;
  final dynamic timestamp;

  const _LifecycleStep({
    required this.title,
    required this.isComplete,
    required this.isCurrent,
    required this.isLast,
    this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    final color = isComplete
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outlineVariant;
    final dateText = timestamp == null || timestamp.toString().isEmpty
        ? null
        : timestamp.toString();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: isComplete ? color : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                  ),
                  child: isComplete
                      ? const Icon(Icons.check, size: 12, color: Colors.white)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: color.withValues(alpha: 0.35),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      color: isComplete
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (dateText != null)
                    Text(
                      dateText,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final double amount;
  final bool emphasize;

  const _AmountRow({
    required this.label,
    required this.amount,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = emphasize
        ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)
        : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('₹${amount.toStringAsFixed(2)}', style: style),
        ],
      ),
    );
  }
}
