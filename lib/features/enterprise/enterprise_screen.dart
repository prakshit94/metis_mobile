import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../components/workspace/workspace_body.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';

enum EnterpriseModule { inventory, analytics, procurement }

class EnterpriseScreen extends StatefulWidget {
  const EnterpriseScreen({super.key, required this.module, this.apiService});
  final EnterpriseModule module;
  final ApiService? apiService;
  @override
  State<EnterpriseScreen> createState() => _EnterpriseScreenState();
}

class _EnterpriseScreenState extends State<EnterpriseScreen> {
  late final api = widget.apiService ?? ApiService();
  final search = TextEditingController();
  Map<String, dynamic> data = {};
  bool loading = true;
  bool updating = false;
  String? error;
  int page = 1;
  int lastPage = 1;
  int generation = 0;
  String filter = '';
  String period = 'last30';
  bool get inventory => widget.module == EnterpriseModule.inventory;
  bool get analytics => widget.module == EnterpriseModule.analytics;
  String get title => inventory
      ? 'Inventory'
      : analytics
      ? 'Analytics'
      : 'Procurement';
  String get permission => inventory
      ? 'stockmanagement-view'
      : analytics
      ? 'analytics-view'
      : 'purchaseorder-view';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.can(permission) || (inventory && !auth.can('product-view'))) {
      setState(() => loading = false);
      return;
    }
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = inventory
          ? await api.getStockWorkspace(
              page: page,
              search: search.text.trim(),
              level: filter,
            )
          : analytics
          ? await api.getAnalyticsWorkspace(period: period)
          : await api.getPurchaseOrders(
              page: page,
              search: search.text.trim(),
              status: filter,
            );
      if (!mounted || request != generation) return;
      setState(() {
        data = response;
        lastPage =
            ((response['meta'] is Map
                        ? response['meta']['last_page']
                        : response['last_page'])
                    as num?)
                ?.toInt() ??
            1;
      });
    } catch (_) {
      if (mounted && request == generation) {
        setState(
          () => error =
              'Unable to load $title. Check your connection and access permissions, then retry.',
        );
      }
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  String label(String value) {
    final spaced = value
        .replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .replaceAll('_', ' ');
    return spaced.isEmpty ? '' : spaced[0].toUpperCase() + spaced.substring(1);
  }

  String cell(dynamic value) {
    if (value == null) return '—';
    if (value is Map) {
      return '${value['name'] ?? value['company_name'] ?? value['firstname'] ?? '—'}';
    }
    if (value is List) return '${value.length} entries';
    return '$value';
  }

  Future<void> review(Map row, String decision) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${label(decision)} purchase order?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Purchase order ${row['po_number'] ?? row['id']} will be updated on the server.',
            ),
            if (decision == 'reject')
              TextField(
                controller: controller,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Rejection reason (required)',
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (decision != 'reject' || controller.text.trim().isNotEmpty) {
                Navigator.pop(c, controller.text.trim());
              }
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(seconds: 1), controller.dispose);
    if (reason == null || !mounted) return;
    setState(() => updating = true);
    try {
      await api.reviewPurchaseOrder('${row['id']}', decision, reason: reason);
      await load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The server rejected this update. Refresh and check the order status or permissions.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => updating = false);
    }
  }

  Widget fields(Map record) => Column(
    children: record.entries
        .where((e) => e.value != null)
        .map(
          (e) => ListTile(
            dense: true,
            title: Text(label('${e.key}')),
            subtitle: SelectableText(cell(e.value)),
          ),
        )
        .toList(),
  );
  Widget recordCard(Map row) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ExpansionTile(
      leading: CircleAvatar(
        backgroundColor: AppTheme.primary.withAlpha(18),
        child: Icon(
          inventory ? Icons.inventory_2_outlined : Icons.receipt_long_outlined,
          color: AppTheme.primary,
        ),
      ),
      title: Text(
        inventory
            ? cell(row['product'])
            : '${row['po_number'] ?? 'Purchase order #${row['id']}'}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        inventory
            ? '${cell(row['warehouse'])} · ${row['available'] ?? row['quantity'] ?? '—'} available'
            : '${cell(row['supplier'])} · ${label('${row['status'] ?? 'unknown'}')} · ₹${row['net_amount'] ?? '—'}',
      ),
      children: [
        fields(Map.fromEntries(row.entries.where((e) => e.value is! List))),
        for (final item in (row['items'] as List? ?? []))
          ListTile(
            title: Text(cell(item['product'])),
            subtitle: Text(
              'Quantity: ${item['quantity'] ?? '—'} · Rate: ${item['unit_price'] ?? item['rate'] ?? '—'}',
            ),
          ),
        if (!inventory &&
            row['status'] == 'pending' &&
            context.read<AuthProvider>().can('purchaseorder-approve'))
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: updating ? null : () => review(row, 'approve'),
                  child: const Text('Approve'),
                ),
                OutlinedButton(
                  onPressed: updating ? null : () => review(row, 'reject'),
                  child: const Text('Reject'),
                ),
              ],
            ),
          ),
      ],
    ),
  );
  Widget table(String name, List rows) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: ExpansionTile(
      title: Text(label(name)),
      subtitle: Text('${rows.length} records'),
      children: [
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No data for this period.'),
          ),
        for (final row in rows.whereType<Map>())
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ExpansionTile(
              title: Text(
                cell(
                  row['name'] ??
                      row['customer_name'] ??
                      row['product_name'] ??
                      row['date'] ??
                      row.values.firstOrNull,
                ),
              ),
              children: [fields(row)],
            ),
          ),
      ],
    ),
  );
  Widget chart(String name, List rows) {
    final records = rows.whereType<Map>().toList();
    final values = records
        .map(
          (r) =>
              num.tryParse('${r['revenue'] ?? r['expense'] ?? 0}')
                  ?.toDouble() ??
              0,
        )
        .toList();
    final maximum = values.fold<double>(0, (a, b) => a > b.abs() ? a : b.abs());
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label(name), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'Values relative to the largest amount in this period.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            if (records.isEmpty) const Text('No activity for this period.'),
            for (var i = 0; i < records.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            cell(records[i]['day'] ?? records[i]['state']),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          '₹${values[i].toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: maximum == 0
                          ? 0
                          : (values[i].abs() / maximum).clamp(0, 1),
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(5),
                      backgroundColor: AppTheme.primary.withAlpha(15),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final allowed =
        auth.can(permission) && (!inventory || auth.can('product-view'));
    final metrics = (analytics ? data['kpis'] : data['stats']) as Map? ?? {};
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            onPressed: loading ? null : load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh $title',
          ),
        ],
      ),
      body: WorkspaceBody(
        child: !allowed
            ? const Center(
                child: Text('You do not have access to this workspace.'),
              )
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  children: [
                    WorkspaceHeading(
                      title: inventory
                          ? 'Stock at a glance'
                          : analytics
                          ? 'Business performance'
                          : 'Purchase order register',
                      subtitle: inventory
                          ? 'Availability and warehouse stock from your authorized inventory.'
                          : analytics
                          ? 'Sales, purchases and customer activity for the selected period.'
                          : 'Review supplier orders and their approval status.',
                      icon: inventory
                          ? Icons.inventory_2_outlined
                          : analytics
                          ? Icons.bar_chart_outlined
                          : Icons.shopping_cart_outlined,
                    ),
                    const SizedBox(height: 12),
                    if (analytics)
                      DropdownButtonFormField<String>(
                        initialValue: period,
                        decoration: const InputDecoration(
                          labelText: 'Reporting period',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'today',
                            child: Text('Today'),
                          ),
                          DropdownMenuItem(
                            value: 'last7',
                            child: Text('Last 7 days'),
                          ),
                          DropdownMenuItem(
                            value: 'last30',
                            child: Text('Last 30 days'),
                          ),
                          DropdownMenuItem(
                            value: 'current_month',
                            child: Text('This month'),
                          ),
                          DropdownMenuItem(
                            value: 'current_year',
                            child: Text('This year'),
                          ),
                        ],
                        onChanged: loading
                            ? null
                            : (v) {
                                period = v!;
                                load();
                              },
                      )
                    else ...[
                      TextField(
                        controller: search,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: inventory
                              ? 'Search product, SKU or warehouse'
                              : 'Search purchase order or supplier',
                        ),
                        onSubmitted: (_) {
                          page = 1;
                          load();
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            (inventory
                                    ? [
                                        '',
                                        'in_stock',
                                        'low_stock',
                                        'out_of_stock',
                                      ]
                                    : ['', 'pending', 'approved', 'rejected'])
                                .map(
                                  (value) => ChoiceChip(
                                    label: Text(
                                      value.isEmpty ? 'All' : label(value),
                                    ),
                                    selected: filter == value,
                                    onSelected: loading
                                        ? null
                                        : (_) {
                                            filter = value;
                                            page = 1;
                                            load();
                                          },
                                  ),
                                )
                                .toList(),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (loading) const LinearProgressIndicator(),
                    if (updating) const LinearProgressIndicator(),
                    if (error != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Text(error!),
                              TextButton(
                                onPressed: load,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      if (metrics.isNotEmpty)
                        LayoutBuilder(
                          builder: (context, constraints) => Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: metrics.entries
                                .map(
                                  (e) => SizedBox(
                                    width: constraints.maxWidth < 400
                                        ? constraints.maxWidth
                                        : (constraints.maxWidth - 12) /
                                                  (constraints.maxWidth > 900
                                                      ? 4
                                                      : 2) -
                                              (constraints.maxWidth > 900
                                                  ? 6
                                                  : 0),
                                    child: Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(18),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              label('${e.key}'),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              [
                                                    'totalSales',
                                                    'totalPurchase',
                                                    'inwardPayments',
                                                    'outwardPayments',
                                                    'salesOutstanding',
                                                    'purchaseOutstanding',
                                                  ].contains('${e.key}')
                                                  ? '₹${cell(e.value)}'
                                                  : cell(e.value),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      const SizedBox(height: 20),
                      if (analytics) ...[
                        for (final entry
                            in ((data['charts'] as Map?) ?? {}).entries)
                          if (entry.value is List)
                            chart('${entry.key}', entry.value as List),
                        for (final entry
                            in ((data['tables'] as Map?) ?? {}).entries)
                          if (entry.value is List)
                            table('${entry.key}', entry.value as List),
                      ] else ...[
                        if (!loading && (data['data'] as List? ?? []).isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                              child: Text('No records match your filters.'),
                            ),
                          ),
                        for (final row
                            in (data['data'] as List? ?? []).whereType<Map>())
                          recordCard(row),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              onPressed: loading || page <= 1
                                  ? null
                                  : () {
                                      page--;
                                      load();
                                    },
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text('Page $page of $lastPage'),
                            IconButton(
                              onPressed: loading || page >= lastPage
                                  ? null
                                  : () {
                                      page++;
                                      load();
                                    },
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
