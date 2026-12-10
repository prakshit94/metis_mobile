import '../../models/sales_product_policy.dart';
import 'checkout_selection_dialog.dart';
import 'order_review_dialog.dart';
import '../../theme/app_theme.dart';
import '../../providers/workspace_navigation.dart';
import 'order_display.dart';
import 'order_record_details.dart';
import 'order_complaint_screen.dart';
import 'nearby_sales_screen.dart';

import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import 'order_address_editor.dart';

import 'dart:async';

import '../../screens/customers_screen.dart';
import 'order_call_log.dart';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../components/workspace/workspace_body.dart';

/// Customer order workspace. Prices and promotions are always quoted by Laravel.
class OrderEntryScreen extends StatefulWidget {
  const OrderEntryScreen({
    super.key,
    required this.customerId,
    this.api,
    this.orderId,
    this.initialOrderDetails,
    this.initialQuantities = const {},
    this.initialWarehouseId,
    this.initialShippingAddressId,
    this.initialBillingAddressId,
    this.onOrderRecorded,
  });
  final Map<int, int> initialQuantities;
  final String? initialWarehouseId,
      initialShippingAddressId,
      initialBillingAddressId;
  final VoidCallback? onOrderRecorded;
  final int customerId;
  final int? orderId;
  final Map<String, dynamic>? initialOrderDetails;
  final ApiService? api;
  @override
  State<OrderEntryScreen> createState() => _OrderEntryScreenState();
}

class _OrderEntryScreenState extends State<OrderEntryScreen> {
  late final ApiService api = widget.api ?? ApiService();
  Map<String, dynamic>? options;
  List<Map<String, dynamic>> products = [];
  final Map<int, int> quantities = {};
  final coupon = TextEditingController();
  String search = '', category = '', stock = 'available';
  List<Map<String, dynamic>> visibleProducts = [];
  int page = 1, lastPage = 1, productTotal = 0, generation = 0;
  bool productsLoading = false;
  Timer? debounce;

  String? warehouse, shipping, billing, offer;
  bool sameAddress = true, wallet = false, future = false, busy = false;
  bool selectingDelivery = false, reconcilingStock = false;
  int stockGeneration = 0;
  DateTime orderDate = DateTime.now(),
      futureDate = DateTime.now().add(const Duration(days: 1));
  String? error;
  String existingStatus = 'pending';
  bool hydrated = false, leaveApproved = false, initialDetailsShown = false;
  Map<String, dynamic> get customer =>
      Map<String, dynamic>.from(options?['initialCustomer'] as Map? ?? {});
  List<Map<String, dynamic>> rows(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : [];
  double number(dynamic value) => double.tryParse('$value') ?? 0;
  String date(DateTime value) => value.toIso8601String().split('T').first;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    coupon.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await api.getOrderCreateOptions(widget.customerId);
      if (widget.orderId != null) {
        final editing = await api.orderWorkspaceRequest(
          '/orders/${widget.orderId}/edit-options',
        );
        data.addAll(
          Map<String, dynamic>.from(editing as Map)..remove('initialCustomer'),
        );
      }

      if (!mounted) return;
      setState(() {
        options = data;
        if (widget.orderId == null && !hydrated) {
          warehouse = widget.initialWarehouseId;
          shipping = widget.initialShippingAddressId;
          billing = widget.initialBillingAddressId ?? shipping;
          sameAddress = billing == shipping;
          quantities.addAll(
            Map.fromEntries(
              widget.initialQuantities.entries.where(
                (entry) => entry.key > 0 && entry.value > 0,
              ),
            ),
          );
          hydrated = true;
        }
        if (widget.orderId != null && !hydrated) {
          final order = data['initialOrder'] as Map;
          warehouse = '${order['warehouse_id']}';
          shipping = '${order['shipping_address_id']}';
          billing = '${order['billing_address_id']}';
          sameAddress = shipping == billing;
          orderDate =
              DateTime.tryParse('${order['order_date']}') ?? DateTime.now();
          existingStatus = '${order['status']}';
          future = existingStatus == 'future_order';
          futureDate =
              DateTime.tryParse('${order['future_order_date']}') ?? futureDate;
          final selectedOffer =
              order['selected_offer_id'] ?? order['applied_offer_id'];
          offer = selectedOffer == null ? null : '$selectedOffer';
          coupon.text = '${order['coupon_code'] ?? ''}';
          wallet = number(order['wallet_amount_used']) > 0;
          for (final item in rows(order['items'])) {
            if (item['is_gift'] == true || item['is_gift'] == 1) continue;
            final product = item['product'];
            if (product is Map) {
              products.add(Map<String, dynamic>.from(product));
              quantities[int.parse('${item['product_id']}')] = number(
                item['quantity'],
              ).toInt();
            }
          }
          hydrated = true;
        }

        error = null;
        final addresses = rows(customer['addresses'])
            .where((a) => a['status'] != 'inactive')
            .toList();
        if (addresses.isNotEmpty) {
          if (!addresses.any((a) => '${a['id']}' == shipping)) {
            shipping = '${addresses.first['id']}';
          }
          if (!addresses.any((a) => '${a['id']}' == billing)) {
            billing = shipping;
          }
        }
        if (addresses.isEmpty) {
          shipping = null;
          billing = null;
        }
        final warehouses = rows(data['warehouses']);
        if (!warehouses.any((w) => '${w['id']}' == warehouse)) warehouse = null;
        if (warehouses.length == 1) warehouse = '${warehouses.first['id']}';
        if (offer != null &&
            !rows(data['activeOffers']).any((o) => '${o['id']}' == offer)) {
          offer = null;
        }
      });
      await loadProducts();
      if (mounted &&
          quantities.isNotEmpty &&
          widget.initialQuantities.isNotEmpty) {
        await refreshSelectedStock();
      }
      if (widget.initialOrderDetails != null &&
          !initialDetailsShown &&
          mounted) {
        initialDetailsShown = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) activityDetails('orders', widget.initialOrderDetails!);
        });
      }
    } catch (e) {
      if (mounted) reportError(e);
    }
  }

  Future<void> loadProducts() async {
    final request = ++generation;
    setState(() => productsLoading = true);
    try {
      final data = await api.orderWorkspaceRequest(
        '/products-search-api',
        query: {
          'q': search,
          'category': category,
          'stock': stock,
          'page': page,
          'perPage': 20,
          'exclude_future_orders': 1,
          if (warehouse != null) 'warehouse_id': warehouse,
        },
      );
      if (!mounted || request != generation) return;
      setState(() {
        final records = rows(data['data']);
        visibleProducts = records
            .where((p) => productPolicy(p).matchesStockFilter(stock))
            .toList();
        for (final product in records) {
          products.removeWhere((p) => '${p['id']}' == '${product['id']}');
          products.add(product);
        }
        lastPage = (data['last_page'] as num?)?.toInt() ?? 1;
        productTotal =
            (data['total'] as num?)?.toInt() ?? visibleProducts.length;
      });
    } catch (e) {
      if (mounted && request == generation) {
        setState(() {
          error = '$e';
          visibleProducts = [];
        });
      }
    } finally {
      if (mounted && request == generation) {
        setState(() => productsLoading = false);
      }
    }
  }

  SalesProductPolicy productPolicy(Map<String, dynamic> product) =>
      SalesProductPolicy(
        product,
        warehouseId: warehouse,
        originalOrder: options?['initialOrder'] is Map
            ? Map<String, dynamic>.from(options!['initialOrder'] as Map)
            : null,
      );

  String stockText(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  void setProductQuantity(Map<String, dynamic> product, int value) {
    final id = int.parse('${product['id']}');
    final policy = productPolicy(product);
    if (value > 0 && !policy.skuEnabled) {
      reportError('This SKU is disabled for the selected warehouse.');
      return;
    }
    final maximum = policy.maxQuantity.floor();
    final next = value.clamp(0, maximum);
    setState(() {
      if (next == 0) {
        quantities.remove(id);
      } else {
        quantities[id] = next;
      }
    });
    if (value > maximum) {
      reportError(
        'Only $maximum units are available for this warehouse, including its overselling allowance.',
      );
    }
  }

  Future<bool> refreshSelectedStock({bool notify = true}) async {
    if (quantities.isEmpty) return false;
    final ticket = ++stockGeneration;
    final targetWarehouse = warehouse;
    final ids = quantities.keys.toList();
    setState(() => reconcilingStock = true);
    try {
      final fresh = <int, Map<String, dynamic>>{};
      for (var start = 0; start < ids.length; start += 100) {
        final batch = ids.skip(start).take(100).toList();
        final data = await api.orderWorkspaceRequest(
          '/products-search-api',
          query: {
            'ids': batch.join(','),
            'warehouse_id': ?targetWarehouse,
            'exclude_future_orders': 1,
            'perPage': 100,
          },
        );
        for (final product in rows(data['data'])) {
          fresh[int.parse('${product['id']}')] = product;
        }
      }
      if (!mounted ||
          ticket != stockGeneration ||
          warehouse != targetWarehouse) {
        return false;
      }
      var removed = 0, adjusted = 0;
      setState(() {
        for (final id in ids) {
          final product = fresh[id];
          if (product == null || !productPolicy(product).skuEnabled) {
            quantities.remove(id);
            removed++;
            continue;
          }
          products.removeWhere((p) => '${p['id']}' == '$id');
          products.add(product);
          final maximum = productPolicy(product).maxQuantity.floor();
          final old = quantities[id] ?? 0;
          if (targetWarehouse != null && old > maximum) {
            if (maximum == 0) {
              quantities.remove(id);
              removed++;
            } else {
              quantities[id] = maximum;
              adjusted++;
            }
          }
        }
      });
      if (notify && (removed > 0 || adjusted > 0)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTheme.warning,
            content: Text(
              'Warehouse stock updated: $removed unavailable product(s) removed; $adjusted quantity adjustment(s).',
            ),
          ),
        );
      }
      return removed > 0 || adjusted > 0;
    } finally {
      if (mounted && ticket == stockGeneration) {
        setState(() => reconcilingStock = false);
      }
    }
  }

  Future<void> changeWarehouse(String? value) async {
    if (value == warehouse) return;
    setState(() {
      warehouse = value;
      page = 1;
    });
    try {
      await loadProducts();
      if (mounted) await refreshSelectedStock();
    } catch (e) {
      if (mounted) reportError(e);
    }
  }

  Future<void> nearby() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => NearbySalesScreen(
        api: api,
        customerId: widget.customerId,
        addressId: shipping,
      ),
    ),
  );

  Future<void> changeQuantity(Map<String, dynamic> product) async {
    final id = int.parse('${product['id']}');
    final input = TextEditingController(text: '${quantities[id] ?? 1}');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${product['name']}'),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Quantity (0 removes product)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final qty = int.tryParse(input.text);
              if (qty != null && qty >= 0) Navigator.pop(ctx, qty);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 500), input.dispose);
    // The dialog route can still animate after its future resolves.
    if (!mounted || value == null) return;
    setProductQuantity(product, value);
  }

  Future<void> pickDate(bool scheduled) async {
    final value = await showDatePicker(
      context: context,
      initialDate: scheduled ? futureDate : orderDate,
      firstDate: scheduled ? DateTime.now() : DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (value != null && mounted) {
      setState(() {
        if (scheduled) {
          futureDate = value;
        } else {
          orderDate = value;
        }
      });
    }
  }

  Map<String, dynamic> payload() {
    final items = products
        .where((p) => quantities[int.tryParse('${p['id']}')] != null)
        .map((p) {
          final qty = quantities[int.parse('${p['id']}')]!;
          return {
            'product_id': p['id'],
            'quantity': qty,
            'unit_price': number(p['selling_price']),
            'discount_amount': 0,
            'tax_amount': 0,
            'total_amount': number(p['selling_price']) * qty,
            'is_gift': 0,
          };
        })
        .toList();
    return {
      if (widget.orderId != null) 'order_id': widget.orderId,
      'type': 'sale',
      'party_id': widget.customerId,
      'warehouse_id': warehouse,
      'shipping_address_id': shipping,
      'billing_address_id': sameAddress ? shipping : billing,
      'order_date': date(orderDate),
      'status': future
          ? 'future_order'
          : existingStatus == 'future_order'
          ? 'pending'
          : existingStatus,
      if (future) 'future_order_date': date(futureDate),
      'items': items,
      'selected_offer_id': offer,
      'applied_offer_id': offer,
      'applied_bogo_ids': [],
      if (coupon.text.trim().isNotEmpty) 'coupon_code': coupon.text.trim(),
      'use_wallet_balance': wallet,
      'total_amount': 0,
      'tax_amount': 0,
      'discount_amount': 0,
      'net_amount': 0,
    };
  }

  void reportError(Object message) {
    if (!mounted) return;
    setState(() => error = '$message');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$message')));
  }

  Future<void> _recordCustomerCall() async {
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OrderCallLog(api: api, customerId: widget.customerId),
      ),
    );
    if (saved == true && mounted) _returnHomeAfterCall();
  }

  void _returnHomeAfterCall() {
    if (!mounted) return;
    // Only the server-acknowledged save completes the customer workspace.
    setState(() => leaveApproved = true);
    context.read<WorkspaceNavigation>().select(0);
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      const SnackBar(content: Text('Call recorded successfully')),
    );
    // Apply PopScope's updated state before closing the profile/order routes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
  }

  Future<void> requestLeave() async {
    if (busy) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard this order draft?'),
        content: const Text(
          'Your selected products and unsaved changes will be lost.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard draft'),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    setState(() => leaveApproved = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<bool> completeDeliveryDetails() async {
    if (warehouse != null &&
        shipping != null &&
        (sameAddress || billing != null)) {
      return true;
    }
    setState(() => selectingDelivery = true);
    try {
      while (true) {
        if (!mounted) return false;
        final result = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => CheckoutSelectionDialog(
            warehouses: rows(options!['warehouses']),
            addresses: rows(customer['addresses'])
                .where((a) => a['status'] != 'inactive')
                .toList(),
            warehouse: warehouse,
            shipping: shipping,
            billing: billing,
            sameAddress: sameAddress,
          ),
        );
        if (!mounted || result == null) return false;
        if (result['add_address'] == true) {
          await manageAddress(null);
          continue;
        }
        final previousWarehouse = warehouse;
        setState(() {
          warehouse = result['warehouse'] as String?;
          shipping = result['shipping'] as String?;
          billing = result['billing'] as String?;
          sameAddress = result['same_address'] == true;
          error = null;
        });
        await loadProducts();
        if (mounted && warehouse != previousWarehouse) {
          await refreshSelectedStock();
        }
        return mounted;
      }
    } finally {
      if (mounted) setState(() => selectingDelivery = false);
    }
  }

  Future<void> review() async {
    if (busy || selectingDelivery) return;
    if (!await completeDeliveryDetails() || !mounted) return;
    if (quantities.isEmpty) {
      reportError('Add at least one product before reviewing this order.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.orderId == null && await refreshSelectedStock()) return;
      if (!mounted) return;
      final request = payload();
      final quote = await api.previewOrder(request);
      if (quote['quote_hash'] is! String ||
          (quote['quote_hash'] as String).length != 64 ||
          quote['items'] is! List ||
          quote['grand_total'] == null ||
          quote['payable'] == null ||
          quote['wallet_amount_used'] == null) {
        throw const FormatException(
          'The server returned an incomplete quote. Please review again.',
        );
      }
      final missingIds = rows(quote['items'])
          .map((item) => '${item['product_id']}')
          .where((id) => !products.any((p) => '${p['id']}' == id))
          .toSet();
      if (missingIds.isNotEmpty) {
        try {
          final result = await api.orderWorkspaceRequest(
            '/products-search-api',
            query: {
              'ids': missingIds.join(','),
              'perPage': 100,
              if (warehouse != null) 'warehouse_id': warehouse,
            },
          );
          for (final p in rows(result['data'])) {
            if (!products.any(
              (existing) => '${existing['id']}' == '${p['id']}',
            )) {
              products.add(p);
            }
          }
        } catch (_) {
          /* Quote remains valid; fall back to the product ID label. */
        }
      }
      if (!mounted) return;
      setState(() => busy = false);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => OrderReviewDialog(
          quote: quote,
          products: products,
          warehouse:
              rows(options!['warehouses'])
                  .where((w) => '${w['id']}' == warehouse)
                  .firstOrNull?['name']
                  ?.toString() ??
              'Warehouse',
          shippingAddress: fullOrderAddress(
            rows(customer['addresses'])
                .where((a) => '${a['id']}' == shipping)
                .first,
          ),
          billingAddress: fullOrderAddress(
            rows(customer['addresses'])
                .where(
                  (a) => '${a['id']}' == (sameAddress ? shipping : billing),
                )
                .first,
          ),
          scheduledDate: future ? date(futureDate) : null,
          offerNotEligible:
              offer != null &&
              '${quote['selected_offer_id']}' != offer &&
              '${quote['applied_offer_id']}' != offer,
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() => busy = true);
      request['expected_quote'] = quote['quote_hash'];
      request['expected_wallet_amount'] = quote['wallet_amount_used'];
      if (widget.orderId == null) {
        await api.placeOrder(request);
      } else {
        await api.orderWorkspaceRequest(
          '/orders/${widget.orderId}',
          method: 'PUT',
          data: request,
        );
      }
      if (!mounted) return;
      if (widget.orderId == null) widget.onOrderRecorded?.call();
      setState(() {
        quantities.clear();
        coupon.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order recorded successfully')),
      );
      if (widget.orderId != null) {
        setState(() {
          busy = false;
          leaveApproved = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, true);
        });
      } else {
        setState(() => busy = false);
        await _recordCustomerCall();
        if (mounted && !leaveApproved) await load();
      }
    } catch (e) {
      if (mounted) reportError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> manageAddress(Map<String, dynamic>? address) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderAddressEditor(
          api: api,
          customerId: widget.customerId,
          address: address,
        ),
      ),
    );
    if (saved == true && mounted) await load();
  }

  Future<void> removeAddress(Map<String, dynamic> address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete address?'),
        content: const Text(
          'This address will no longer be available for new orders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep address'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await api.orderWorkspaceRequest(
        '/customers/${widget.customerId}/addresses/${address['id']}',
        method: 'DELETE',
      );
      if (mounted) await load();
    } catch (e) {
      if (mounted) reportError(e);
    }
  }

  Future<void> activityDetails(String kind, Map<String, dynamic> record) async {
    final canEdit = context.read<AuthProvider>().can('orders.edit');
    final canConfirm = context.read<AuthProvider>().can('orders.confirm');
    final canCancel = context.read<AuthProvider>().can('orders.cancel');
    final canComplain = context.read<AuthProvider>().can('complaints.create');
    final isOrder = kind == 'orders' || kind == 'future_orders';
    if (isOrder) {
      try {
        final response = await api.orderWorkspaceRequest(
          '/orders/${record['id']}',
        );
        record = {
          ...record,
          ...Map<String, dynamic>.from(response['order'] as Map),
        };
      } catch (e) {
        if (mounted) reportError(e);
      }
      if (!mounted) return;
    }
    final status = '${record['status']}';
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isOrder
              ? '${record['order_no'] ?? record['order_number'] ?? 'Order #${record['id']}'}'
              : 'Record details',
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: OrderRecordDetails(record: record),
          ),
        ),
        actions: [
          if (isOrder &&
              canComplain &&
              [
                'dispatched',
                'delivered',
                'returned',
                'return_requested',
                'delivery_attempted',
              ].contains(status))
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'complaint'),
              child: const Text('Raise complaint'),
            ),
          if (isOrder &&
              canEdit &&
              ![
                'dispatched',
                'cancelled',
                'delivered',
                'returned',
              ].contains(status))
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'edit'),
              child: const Text('Edit order'),
            ),
          if (isOrder &&
              canConfirm &&
              ['pending', 'pending_confirmation'].contains(status))
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'confirm'),
              child: const Text('Confirm / schedule'),
            ),
          if (isOrder &&
              canCancel &&
              ![
                'delivered',
                'cancelled',
                'returned',
                'return_requested',
                'dispatched',
                'delivery_attempted',
              ].contains(status))
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Cancel order'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'complaint') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrderComplaintScreen(api: api, order: record),
        ),
      );
      if (mounted) await load();
    } else if (action == 'edit') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrderEntryScreen(
            customerId: widget.customerId,
            orderId: int.parse('${record['id']}'),
            api: api,
          ),
        ),
      );
      if (mounted) await load();
    } else {
      await orderAction(record, action);
    }
  }

  Future<void> orderAction(Map record, String action) async {
    final notes = TextEditingController();
    String? reason;
    bool schedule = false;
    DateTime scheduled = DateTime.now().add(const Duration(days: 1));
    final reasons = rows(
      options![action == 'cancel' ? 'cancelReasons' : 'rescheduleReasons'],
    );
    final details = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(action == 'cancel' ? 'Cancel order' : 'Confirm order'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (action == 'confirm')
                    SwitchListTile(
                      title: const Text('Schedule confirmation'),
                      value: schedule,
                      onChanged: (v) => update(() => schedule = v),
                    ),
                  if (action == 'cancel' || schedule)
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Reason'),
                      items: reasons.map((r) {
                        final value = '${r['name'] ?? r['reason'] ?? r['id']}';
                        return DropdownMenuItem(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (v) => reason = v,
                    ),
                  if (schedule)
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: scheduled,
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null && ctx.mounted) {
                          update(() => scheduled = picked);
                        }
                      },
                      child: Text('Confirmation date: ${date(scheduled)}'),
                    ),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () {
                if ((action == 'cancel' || schedule) && reason == null) return;
                Navigator.pop(ctx, {
                  'action': schedule ? 'schedule' : 'confirm',
                  'reason': reason,
                  'notes': notes.text,
                  if (schedule) 'scheduled_date': date(scheduled),
                });
              },
              child: Text(action == 'cancel' ? 'Cancel order' : 'Confirm'),
            ),
          ],
        ),
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 500), notes.dispose);
    if (details == null || !mounted) return;
    setState(() => busy = true);
    try {
      await api.orderWorkspaceRequest(
        '/orders/${record['id']}/$action',
        data: details,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order updated successfully')),
        );
        await load();
      }
    } catch (e) {
      if (mounted) reportError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _balanceBadge(String label, double amount, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: color.withAlpha(12),
      border: Border.all(color: color.withAlpha(35)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: color, fontSize: 11)),
        const SizedBox(height: 4),
        Text(
          '₹${amount.toStringAsFixed(2)}',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ],
    ),
  );

  Widget section(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  switch (title) {
                    'Customer profile' => Icons.person_outline,
                    'Saved addresses' => Icons.location_on_outlined,
                    'Delivery & order details' => Icons.local_shipping_outlined,
                    'Products' => Icons.inventory_2_outlined,
                    'Selected products' => Icons.shopping_bag_outlined,
                    'Offers & payment' => Icons.local_offer_outlined,
                    _ => Icons.history_outlined,
                  },
                  size: 18,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    ),
  );
  Widget addressSelect(
    String label,
    String? value,
    ValueChanged<String?> changed,
  ) {
    final addresses = rows(customer['addresses'])
        .where((a) => a['status'] != 'inactive')
        .toList();
    final selected = addresses.where((a) => '${a['id']}' == value).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: ValueKey(
          '$label-$value-${addresses.map((a) => a['id']).join(',')}',
        ),
        borderRadius: BorderRadius.circular(12),
        onTap: busy
            ? null
            : () async {
                final id = await showModalBottomSheet<String>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (ctx) => DraggableScrollableSheet(
                    expand: false,
                    initialChildSize: .65,
                    maxChildSize: .9,
                    builder: (ctx, scroll) => ListView(
                      controller: scroll,
                      padding: const EdgeInsets.all(20),
                      children: [
                        Text(label, style: Theme.of(ctx).textTheme.titleLarge),
                        const SizedBox(height: 16),
                        ...addresses.map(
                          (a) => ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                            title: Text('${a['label'] ?? 'Address'}'),
                            subtitle: Text(fullOrderAddress(a)),
                            trailing: '${a['id']}' == value
                                ? const Icon(Icons.check_circle_outline)
                                : null,
                            onTap: () => Navigator.pop(ctx, '${a['id']}'),
                          ),
                        ),
                        if (addresses.isEmpty)
                          const Text('Add a customer address first.'),
                      ],
                    ),
                  ),
                );
                if (mounted && id != null) changed(id);
              },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Icons.expand_more),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${selected?['label'] ?? 'Select address'}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (selected != null) ...[
                const SizedBox(height: 6),
                Text(fullOrderAddress(selected)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget select(
    String label,
    String? value,
    List<Map<String, dynamic>> data,
    ValueChanged<String?> changed, {
    bool optional = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label-$value-${data.map((e) => e['id']).join(',')}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        if (optional)
          const DropdownMenuItem(value: '', child: Text('No offer')),
        ...data.map(
          (item) => DropdownMenuItem(
            value: '${item['id']}',
            child: Text(
              '${item['name'] ?? item['label'] ?? item['code'] ?? item['id']}${item['village'] is Map ? ' • ${item['village']['name'] ?? item['village']['village_name'] ?? ''}' : ''}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: busy ? null : changed,
    ),
  );
  Widget checkoutButton() => FilledButton.icon(
    onPressed: busy || productsLoading || selectingDelivery || reconcilingStock
        ? null
        : review,
    icon: busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.receipt_long_outlined),
    label: Text(
      busy
          ? 'Processing…'
          : 'Review ${widget.orderId == null ? 'order' : 'changes'} • ${quantities.values.fold<int>(0, (a, b) => a + b)} units',
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: leaveApproved || (quantities.isEmpty && !busy),
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) requestLeave();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.orderId == null
              ? 'Create order'
              : 'Edit order #${widget.orderId}',
        ),
      ),
      bottomNavigationBar: options == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: checkoutButton(),
              ),
            ),
      body: options == null
          ? Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(error!),
                        TextButton(onPressed: load, child: const Text('Retry')),
                      ],
                    ),
            )
          : AbsorbPointer(
              absorbing: busy || reconcilingStock,
              child: WorkspaceBody(
                maxWidth: 900,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    WorkspaceHeading(
                      title:
                          customer['name']?.toString() ??
                          [
                                customer['firstname'],
                                customer['middlename'],
                                customer['lastname'],
                              ]
                              .where((v) => v != null && '$v'.isNotEmpty)
                              .join(' '),
                      subtitle:
                          '${customer['phone'] ?? ''} • Customer #${widget.customerId}',
                      icon: Icons.person_outline,
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    section('Customer profile', [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _balanceBadge(
                            'Wallet balance',
                            number(customer['wallet_balance']),
                            AppTheme.success,
                          ),
                          _balanceBadge(
                            'Outstanding',
                            number(customer['calculated_outstanding']),
                            number(customer['calculated_outstanding']) > 0
                                ? AppTheme.warning
                                : AppTheme.secondary,
                          ),
                        ],
                      ),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Contact, business & agriculture'),
                        children: [
                          for (final entry in {
                            'Alternate phone': 'alternatemobile',
                            'Email': 'email',
                            'Relative': 'relative_name',
                            'Relative phone': 'relative_phone',
                            'Company': 'company_name',
                            'GST': 'gst_no',
                            'PAN': 'pan_no',
                            'Land area': 'land_area',
                            'Land unit': 'land_unit',
                            'Crops': 'crops',
                            'Irrigation': 'irrigation_type',
                            'Credit limit': 'credit_limit',
                            'Credit days': 'credit_days',
                            'Total referrals': 'total_farmers_referred',
                            'Referred orders': 'total_referred_orders_placed',
                            'Delivered referrals':
                                'total_referred_orders_delivered',
                            'Complaints': 'total_complaints',
                            'Active complaints': 'active_complaints',
                          }.entries)
                            if (customer[entry.value] != null)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(entry.key),
                                subtitle: Text(
                                  customer[entry.value] is List
                                      ? (customer[entry.value] as List).join(
                                          ', ',
                                        )
                                      : '${customer[entry.value]}',
                                ),
                              ),
                          if (customer['referrer'] is Map)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Referred by'),
                              subtitle: Text(
                                '${customer['referrer']['firstname'] ?? ''} ${customer['referrer']['lastname'] ?? ''}',
                              ),
                            ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit customer & addresses'),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CustomersScreen(
                                    initialCustomer: customer,
                                    returnToPreviousScreen: true,
                                  ),
                                ),
                              );
                              if (mounted) await load();
                            },
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.phone_outlined),
                            label: const Text('Record call'),
                            onPressed: _recordCustomerCall,
                          ),
                        ],
                      ),
                    ]),
                    section('Saved addresses', [
                      ...rows(customer['addresses'])
                          .where((a) => a['status'] != 'inactive')
                          .toList()
                          .map(
                            (a) => Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${a['label'] ?? 'Address'}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Edit address',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => manageAddress(a),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete address',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => removeAddress(a),
                                      ),
                                    ],
                                  ),
                                  Text(fullOrderAddress(a)),
                                ],
                              ),
                            ),
                          ),
                      TextButton.icon(
                        onPressed: () => manageAddress(null),
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: const Text('Add address'),
                      ),
                    ]),
                    section('Delivery & order details', [
                      select(
                        'Warehouse',
                        warehouse,
                        rows(options!['warehouses']),
                        changeWarehouse,
                      ),
                      addressSelect(
                        'Shipping address',
                        shipping,
                        (v) => setState(() => shipping = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Bill to shipping address'),
                        value: sameAddress,
                        onChanged: (v) => setState(() => sameAddress = v),
                      ),
                      if (!sameAddress)
                        addressSelect(
                          'Billing address',
                          billing,
                          (v) => setState(() => billing = v),
                        ),
                      TextButton.icon(
                        onPressed: () => pickDate(false),
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text('Order date: ${date(orderDate)}'),
                      ),
                    ]),
                    section('Products', [
                      if (warehouse == null)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Select a warehouse to see its stock and SKU availability.',
                          ),
                        ),
                      TextField(
                        decoration: const InputDecoration(
                          labelText: 'Search products',
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (v) {
                          search = v;
                          page = 1;
                          debounce?.cancel();
                          debounce = Timer(
                            const Duration(milliseconds: 350),
                            loadProducts,
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      if (productsLoading) const LinearProgressIndicator(),
                      select(
                        'Category',
                        category,
                        [
                          {'id': '', 'name': 'All categories'},
                          ...rows(options!['categories'])
                              .expand((c) => [c, ...rows(c['children'])]),
                        ],
                        (v) {
                          setState(() {
                            category = v ?? '';
                            page = 1;
                          });
                          loadProducts();
                        },
                      ),
                      select(
                        'Stock',
                        stock,
                        [
                          {'id': 'available', 'name': 'Available'},
                          {'id': 'low-stock', 'name': 'Low stock'},
                          {'id': 'out-of-stock', 'name': 'Out of stock'},
                        ],
                        (v) {
                          setState(() {
                            stock = v ?? 'available';
                            page = 1;
                          });
                          loadProducts();
                        },
                      ),
                      if (!productsLoading && visibleProducts.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No eligible products match this warehouse and stock filter.',
                          ),
                        ),
                      ...visibleProducts.map((p) {
                        final id = int.parse('${p['id']}');
                        final qty = quantities[id] ?? 0;
                        final policy = productPolicy(p);
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  OrderProductImage(product: p),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${p['name']}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                        const SizedBox(height: 4),
                                        Text('${p['sku'] ?? ''}'),
                                        Text(
                                          '₹${number(p['selling_price']).toStringAsFixed(2)} before GST • Stock: ${stockText(policy.remainingStock(qty))}${policy.allowOverselling ? ' • Oversell: ${stockText(policy.remainingOversell(qty))}' : ''}',
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  IconButton(
                                    tooltip: 'Remove one',
                                    onPressed: qty == 0
                                        ? null
                                        : () => setState(() {
                                            if (qty == 1) {
                                              quantities.remove(id);
                                            } else {
                                              quantities[id] = qty - 1;
                                            }
                                          }),
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => changeQuantity(p),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Text('$qty'),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Add one',
                                    onPressed: policy.canAdd(qty)
                                        ? () => setProductQuantity(p, qty + 1)
                                        : null,
                                    icon: const Icon(Icons.add_circle_outline),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      Text(
                        '${quantities.length} products selected • $productTotal results',
                      ),
                    ]),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous page',
                          onPressed: page > 1 && !productsLoading
                              ? () {
                                  page--;
                                  loadProducts();
                                }
                              : null,
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Text(
                            'Page $page of $lastPage',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next page',
                          onPressed: page < lastPage && !productsLoading
                              ? () {
                                  page++;
                                  loadProducts();
                                }
                              : null,
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    if (quantities.isNotEmpty)
                      section(
                        'Selected products',
                        products
                            .where(
                              (p) => quantities.containsKey(
                                int.parse('${p['id']}'),
                              ),
                            )
                            .map(
                              (p) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: OrderProductImage(
                                  product: p,
                                  size: 44,
                                ),
                                title: Text('${p['name']}'),
                                subtitle: Text(
                                  '${quantities[int.parse('${p['id']}')]} units',
                                ),
                                trailing: TextButton(
                                  onPressed: () => changeQuantity(p),
                                  child: const Text('Edit quantity'),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    section('Offers & payment', [
                      select(
                        'Offer',
                        offer,
                        rows(options!['activeOffers']),
                        (v) => setState(() => offer = v == '' ? null : v),
                        optional: true,
                      ),
                      if (offer != null)
                        ...rows(options!['activeOffers'])
                            .where((o) => '${o['id']}' == offer)
                            .map(
                              (o) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  '${o['description'] ?? o['type'] ?? ''} • Minimum spend: ₹${number(o['min_spend']).toStringAsFixed(2)} • Cashback: ${o['cashback_percent'] ?? 0}% + ₹${number(o['cashback_fixed']).toStringAsFixed(2)}',
                                ),
                              ),
                            ),
                      TextField(
                        controller: coupon,
                        decoration: const InputDecoration(
                          labelText: 'Coupon code',
                          helperText: 'Eligibility is checked when you review the order',
                        ),
                      ),
                      if (rows(options!['activeCoupons']).isNotEmpty)
                        Wrap(
                          spacing: 8,
                          children: rows(options!['activeCoupons'])
                              .map(
                                (c) => ActionChip(
                                  label: Text('${c['code']}'),
                                  onPressed: () => setState(
                                    () => coupon.text = '${c['code']}',
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Use available wallet balance'),
                        value: wallet,
                        onChanged: (v) => setState(() => wallet = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Schedule as a future order'),
                        value: future,
                        onChanged: (v) => setState(() => future = v),
                      ),
                      if (future)
                        TextButton(
                          onPressed: () => pickDate(true),
                          child: Text('Scheduled date: ${date(futureDate)}'),
                        ),
                    ]),
                    TextButton.icon(
                      onPressed: nearby,
                      icon: const Icon(Icons.insights_outlined),
                      label: const Text('Nearby selling insights'),
                    ),
                    section('Customer activity', [
                      ...{
                        'Orders': 'orders',
                        'Future orders': 'future_orders',
                        'Wallet transactions': 'wallet_transactions',
                        'Referrals': 'referrals',
                        'Call history': 'call_logs',
                      }.entries.map((entry) {
                        final data = entry.value == 'future_orders'
                            ? rows(customer['orders'])
                                  .where((o) => o['status'] == 'future_order')
                                  .toList()
                            : entry.value == 'orders'
                            ? rows(customer['orders'])
                                  .where((o) => o['status'] != 'future_order')
                                  .toList()
                            : rows(customer[entry.value]);
                        return ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text('${entry.key} (${data.length})'),
                          children: data.isEmpty
                              ? [
                                  const ListTile(
                                    title: Text('No records available'),
                                  ),
                                ]
                              : data
                                    .map(
                                      (r) => ListTile(
                                        onTap: () =>
                                            activityDetails(entry.value, r),
                                        title: Text(
                                          '${r['order_no'] ?? r['order_number'] ?? r['name'] ?? r['description'] ?? r['notes'] ?? '#${r['id']}'}',
                                        ),
                                        subtitle: Text(
                                          '${r['status'] ?? r['type'] ?? ''} • ${r['created_at'] ?? ''}',
                                        ),
                                        trailing:
                                            r['net_amount'] != null ||
                                                r['amount'] != null
                                            ? Text(
                                                '₹${r['net_amount'] ?? r['amount']}',
                                              )
                                            : null,
                                      ),
                                    )
                                    .toList(),
                        );
                      }),
                    ]),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    ),
  );
}
