import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import 'order_register_policy.dart';
import 'order_register_widgets.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.api,
    required this.id,
    required this.can,
    required this.onAction,
  });
  final ApiService api;
  final String id;
  final bool Function(String) can;
  final Future<void> Function(String, Map<String, dynamic>) onAction;
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Map<String, dynamic>? order;
  bool loading = true;
  bool busy = false;
  String? error;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final ticket = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await widget.api.orderWorkspaceRequest(
        '/orders/${widget.id}',
      );
      final record = orderMap(response['order']);
      if (record['id'] == null) throw const FormatException('Missing order');
      if (mounted && ticket == generation) setState(() => order = record);
    } catch (e) {
      if (mounted && ticket == generation) {
        setState(
          () => error = e is ApiActionException
              ? e.message
              : 'Could not refresh this order. Retry.',
        );
      }
    } finally {
      if (mounted && ticket == generation) setState(() => loading = false);
    }
  }

  Future<void> act(String action) async {
    if (busy || order == null) return;
    setState(() => busy = true);
    try {
      await widget.onAction(action, order!);
      if (mounted) await load();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(orderText(order?['order_no'], 'Order details')),
      actions: [
        IconButton(
          onPressed: loading || busy ? null : load,
          tooltip: 'Refresh order',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
            ),
            children: [
              if (loading) const LinearProgressIndicator(),
              if (busy) const Text('Order action in progress…'),
              if (error != null)
                Column(
                  children: [
                    Text(error!),
                    TextButton(
                      onPressed: load,
                      child: const Text('Retry order details'),
                    ),
                  ],
                ),
              if (order != null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OrderStatusBadge(
                      status: OrderRegisterPolicy.status(order!),
                      label: order!['status_label']?.toString(),
                    ),
                    OrderStatusBadge(
                      status: OrderRegisterPolicy.paymentStatus(order!),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  orderDate(order!['order_date']),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final action in OrderRegisterPolicy.actions(
                      order!,
                      widget.can,
                    ).where((a) => !['view', 'items'].contains(a)))
                      OutlinedButton(
                        onPressed: busy || loading || error != null
                            ? null
                            : () => act(action),
                        child: Text(
                          OrderRegisterPolicy.actionLabels[action] ?? action,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                OrderRegisterDetails(order: order!),
                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
