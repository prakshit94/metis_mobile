import 'order_display.dart';

import 'package:flutter/material.dart';

import '../../components/workspace/workspace_body.dart';
import '../../services/api_service.dart';

class NearbySalesScreen extends StatefulWidget {
  const NearbySalesScreen({
    super.key,
    required this.api,
    required this.customerId,
    this.addressId,
  });
  final ApiService api;
  final int customerId;
  final String? addressId;
  @override
  State<NearbySalesScreen> createState() => _NearbySalesScreenState();
}

class _NearbySalesScreenState extends State<NearbySalesScreen> {
  int days = 90, generation = 0;
  String scope = 'auto';
  Map? data;
  String? error;
  bool loading = true;
  List<Map> rows(dynamic data) =>
      data is List ? data.whereType<Map>().toList() : [];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.orderWorkspaceRequest(
        '/orders/nearby-selling-insights',
        query: {
          'customer_id': widget.customerId,
          if (widget.addressId != null) 'address_id': widget.addressId,
          'period_days': days,
          'scope': scope,
        },
      );
      if (mounted && request == generation) {
        setState(() => data = result['data'] as Map);
      }
    } catch (e) {
      if (mounted && request == generation) setState(() => error = '$e');
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nearby selling insights')),
    body: WorkspaceBody(
      maxWidth: 900,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<int>(
            initialValue: days,
            decoration: const InputDecoration(labelText: 'Period'),
            items: [30, 90, 180, 365]
                .map(
                  (v) =>
                      DropdownMenuItem(value: v, child: Text('Last $v days')),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) {
                days = v;
                load();
              }
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: scope,
            decoration: const InputDecoration(labelText: 'Location'),
            items: ['auto', 'village', 'pincode', 'district']
                .map(
                  (v) => DropdownMenuItem(
                    value: v,
                    child: Text(v == 'auto' ? 'Automatic locality' : v),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) {
                scope = v;
                load();
              }
            },
          ),
          const SizedBox(height: 20),
          if (loading) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (data != null && !loading) ...[
            Text(
              '${data!['customer_count'] ?? 0} nearby buyers • ${data!['location_level'] ?? ''}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            const Text('Popular products'),
            ...rows(data!['products']).map(
              (p) => Card(
                child: ListTile(
                  leading: OrderProductImage(
                    product: Map<String, dynamic>.from(p),
                    size: 48,
                  ),
                  title: Text('${p['name']}'),
                  subtitle: Text(
                    '${p['units_sold']} units • ${p['buyer_count']} buyers • ${p['order_count']} orders\nSales ₹${p['sales_value']}',
                  ),
                ),
              ),
            ),
            if (rows(data!['products']).isEmpty)
              const ListTile(
                title: Text('No recent product sales for this location'),
              ),
            const SizedBox(height: 16),
            const Text('Recent buyers'),
            ...rows(data!['customers']).map(
              (c) => Card(
                child: ListTile(
                  title: Text('${c['name']}'),
                  subtitle: Text(
                    '${c['village_name'] ?? ''} • ${c['recent_order_count']} orders\nLast purchase: ${c['last_purchase_at'] ?? ''}',
                  ),
                ),
              ),
            ),
            if (rows(data!['customers']).isEmpty)
              const ListTile(title: Text('No nearby buyers for this period')),
          ],
        ],
      ),
    ),
  );
}
