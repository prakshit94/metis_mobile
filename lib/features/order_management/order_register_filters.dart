import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import 'order_register_policy.dart';

class OrderMultiPicker extends StatefulWidget {
  const OrderMultiPicker({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
  });
  final String title;
  final Map<String, String> options;
  final List<String> selected;
  @override
  State<OrderMultiPicker> createState() => _OrderMultiPickerState();
}

class _OrderMultiPickerState extends State<OrderMultiPicker> {
  late final selected = widget.selected.toSet();
  String query = '';
  @override
  Widget build(BuildContext context) {
    final options = widget.options.entries
        .where((e) => e.value.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.pop(context, selected.toList()),
            child: Text('Apply ${selected.length} selections'),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search options',
              ),
              onChanged: (v) => setState(() => query = v),
            ),
          ),
          Wrap(
            spacing: 12,
            children: [
              TextButton(
                onPressed: () =>
                    setState(() => selected.addAll(options.map((o) => o.key))),
                child: const Text('Select visible'),
              ),
              TextButton(
                onPressed: () => setState(selected.clear),
                child: const Text('Clear selections'),
              ),
            ],
          ),
          Expanded(
            child: options.isEmpty
                ? const Center(child: Text('No options found.'))
                : ListView.builder(
                    itemCount: options.length,
                    itemBuilder: (_, i) => CheckboxListTile(
                      value: selected.contains(options[i].key),
                      title: Text(options[i].value),
                      onChanged: (v) => setState(
                        () => v == true
                            ? selected.add(options[i].key)
                            : selected.remove(options[i].key),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class OrderRegisterFilterScreen extends StatefulWidget {
  const OrderRegisterFilterScreen({
    super.key,
    required this.api,
    required this.filters,
    required this.metadata,
    required this.can,
  });
  final ApiService api;
  final OrderRegisterFilters filters;
  final Map<String, dynamic> metadata;
  final bool Function(String) can;
  @override
  State<OrderRegisterFilterScreen> createState() =>
      _OrderRegisterFilterScreenState();
}

class _OrderRegisterFilterScreenState extends State<OrderRegisterFilterScreen> {
  late OrderRegisterFilters draft = widget.filters.copy();
  late Map<String, dynamic> metadata = {...widget.metadata};
  bool loading = false;
  String? error;
  int generation = 0;
  int dateRevision = 0;
  Future<void> refreshOptions() async {
    final ticket = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.getOrders(
        queryParameters: {
          ...draft.query(),
          'limit': 1,
          'page': 1,
          'include_options': 1,
        },
      );
      if (mounted && ticket == generation) {
        setState(() => metadata = {...metadata, ...result});
      }
    } catch (_) {
      if (mounted && ticket == generation) {
        setState(
          () => error = 'Filter options could not refresh. Retry before choosing a location.',
        );
      }
    } finally {
      if (mounted && ticket == generation) setState(() => loading = false);
    }
  }

  Map<String, String> options(String key) {
    if (key == 'status') {
      return {
        for (final s
            in (metadata['allowed_filter_statuses'] as List? ??
                OrderRegisterPolicy.statuses))
          '$s': orderLabel('$s'),
      };
    }
    if (key == 'payment_status') {
      return {
        for (final s in OrderRegisterPolicy.paymentStatuses) s: orderLabel(s),
      };
    }
    if (key == 'product' || key == 'warehouse') {
      return {
        for (final o in orderRows(
          metadata[key == 'product' ? 'products' : 'warehouses'],
        ))
          '${o['id']}':
              '${o['name']}${o['sku'] == null ? '' : ' · ${o['sku']}'}',
      };
    }
    return {
      for (final value
          in (metadata[const {
                    'carrier': 'carriers',
                    'state': 'states',
                    'district': 'districts',
                    'taluka': 'talukas',
                    'village': 'villages',
                  }[key]]
                  as List? ??
              []))
        '$value': '$value',
    };
  }

  Future<void> pick(String key, String label, List<String> selected) async {
    final values = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderMultiPicker(
          title: label,
          options: options(key),
          selected: selected,
        ),
      ),
    );
    if (values == null || !mounted) return;
    setState(() {
      if (key == 'status') {
        draft.statuses = values;
      } else if (key == 'payment_status') {
        draft.payments = values;
      } else {
        draft.choices[key] = values;
      }
      final hierarchy = ['state', 'district', 'taluka', 'village'];
      final index = hierarchy.indexOf(key);
      if (index >= 0) {
        for (final child in hierarchy.skip(index + 1)) {
          draft.choices[child] = [];
        }
      }
    });
    if (['state', 'district', 'taluka'].contains(key)) await refreshOptions();
  }

  Widget multi(String key, String label, List<String> selected) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(
      selected.isEmpty
          ? key == 'status'
                ? 'No statuses selected'
                : 'All'
          : selected.map((v) => options(key)[v] ?? v).join(', '),
    ),
    trailing: const Icon(Icons.tune, size: 20),
    onTap: loading ? null : () => pick(key, label, selected),
  );
  Future<void> range(bool dispatch) async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: dispatch ? draft.dispatchDates : draft.customDates,
    );
    if (result == null && mounted && !dispatch) {
      setState(() => dateRevision++);
    }
    if (result != null && mounted) {
      setState(() {
        if (dispatch) {
          draft.dispatchDates = result;
        } else {
          draft.customDates = result;
          draft.date = 'custom';
        }
      });
    }
  }

  void resetFilters() {
    final value = OrderRegisterFilters()..search = draft.search;
    final allowed = metadata['allowed_filter_statuses'];
    if (allowed is List) value.statuses.retainWhere(allowed.contains);
    setState(() => draft = value);
    refreshOptions();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Filter & sort orders'),
      actions: [
        TextButton(onPressed: resetFilters, child: const Text('Reset')),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: loading ? null : () => Navigator.pop(context, draft),
          child: const Text('Apply filters'),
        ),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          Column(
            children: [
              Text(error!),
              TextButton(
                onPressed: refreshOptions,
                child: const Text('Retry options'),
              ),
            ],
          ),
        if (widget.can('orders.filter_status'))
          multi('status', 'Order status', draft.statuses),
        multi('payment_status', 'Payment status', draft.payments),
        if (widget.can('orders.filter_date')) ...[
          DropdownButtonFormField<String>(
            key: ValueKey('date-${draft.date}-$dateRevision'),
            initialValue: draft.date,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Order date'),
            items:
                const {
                      'all': 'All dates',
                      'today': 'Today',
                      'yesterday': 'Yesterday',
                      '7d': 'Last 7 days',
                      '30d': 'Last 30 days',
                      'this_month': 'This month',
                      'prev_month': 'Previous month',
                      'this_year': 'This year',
                      'custom': 'Custom range',
                    }.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
            onChanged: (v) {
              if (v == 'custom') {
                range(false);
              } else if (v != null) {
                setState(() => draft.date = v);
              }
            },
          ),
          if (draft.customDates != null && draft.date == 'custom')
            TextButton(
              onPressed: () => range(false),
              child: Text(
                '${orderDay(draft.customDates!.start)} — ${orderDay(draft.customDates!.end)}',
              ),
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Dispatch date range'),
            subtitle: Text(
              draft.dispatchDates == null
                  ? 'Any dispatch date'
                  : '${orderDay(draft.dispatchDates!.start)} — ${orderDay(draft.dispatchDates!.end)}',
            ),
            trailing: draft.dispatchDates == null
                ? const Icon(Icons.date_range)
                : IconButton(
                    tooltip: 'Clear dispatch dates',
                    onPressed: () => setState(() => draft.dispatchDates = null),
                    icon: const Icon(Icons.close),
                  ),
            onTap: () => range(true),
          ),
        ],
        const SizedBox(height: 12),
        if (widget.can('orders.filter_fulfillment'))
          DropdownButtonFormField<String>(
            key: ValueKey('fulfillment-${draft.fulfillment}'),
            initialValue: draft.fulfillment ?? 'all',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Fulfillment'),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('All orders')),
              DropdownMenuItem(
                value: 'fulfillable',
                child: Text('Fulfillable'),
              ),
              DropdownMenuItem(
                value: 'unfulfillable',
                child: Text('Unfulfillable'),
              ),
            ],
            onChanged: (v) =>
                setState(() => draft.fulfillment = v == 'all' ? null : v),
          ),
        for (final e in const {
          'product': 'Products',
          'carrier': 'Carriers',
          'warehouse': 'Warehouses',
          'state': 'States',
          'district': 'Districts',
          'taluka': 'Talukas',
          'village': 'Villages',
        }.entries)
          if (widget.can('orders.filter_${e.key}'))
            multi(e.key, e.value, draft.choices[e.key]!),
        const Divider(),
        DropdownButtonFormField<String>(
          key: ValueKey('sort-${draft.sort}'),
          initialValue: draft.sort,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Sort by'),
          items:
              const {
                    'id': 'Order ID',
                    'order_no': 'Order number',
                    'net_amount': 'Order value',
                    'order_date': 'Order date',
                    'status': 'Status',
                  }.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
          onChanged: (v) => setState(() => draft.sort = v!),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          key: ValueKey('direction-${draft.direction}'),
          initialValue: draft.direction,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Sort direction'),
          items: const [
            DropdownMenuItem(value: 'desc', child: Text('Descending')),
            DropdownMenuItem(value: 'asc', child: Text('Ascending')),
          ],
          onChanged: (v) => setState(() => draft.direction = v!),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(
          key: ValueKey('limit-${draft.limit}'),
          initialValue: draft.limit,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Orders per page'),
          items: [10, 15, 25, 50, 100]
              .map(
                (v) => DropdownMenuItem(value: v, child: Text('$v per page')),
              )
              .toList(),
          onChanged: (v) => setState(() => draft.limit = v!),
        ),
        const SizedBox(height: 24),
      ],
    ),
  );
}
