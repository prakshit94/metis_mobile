import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../components/workspace/workspace_body.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_drawer.dart';
import '../features/order_entry/order_entry_screen.dart';
import '../features/order_entry/order_record_details.dart';
import '../features/order_management/order_action_form.dart';
import '../features/order_management/order_detail_screen.dart';
import '../features/order_management/order_import_screen.dart';
import '../features/order_management/order_register_filters.dart';
import '../features/order_management/order_register_policy.dart';
import '../features/order_management/order_register_widgets.dart';
import 'customers_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.isRoot = false, this.apiService});
  final bool isRoot;
  final ApiService? apiService;
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late final api = widget.apiService ?? ApiService();
  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? debounce;
  OrderRegisterFilters filters = OrderRegisterFilters();
  List<Map<String, dynamic>> orders = [];
  Map<String, dynamic> metadata = {};
  final selected = <String>{};
  final updating = <String>{};
  bool loading = true;
  bool transferBusy = false;
  bool receivedOptions = false;
  int generation = 0;
  int page = 1, lastPage = 1, total = 0;
  String? error;
  bool can(String permission) => context.read<AuthProvider>().can(permission);
  @override
  void initState() {
    super.initState();
    if (can('orders.view')) {
      load();
    } else {
      loading = false;
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load({int? targetPage, bool options = false}) async {
    debounce?.cancel();
    if (!can('orders.view')) return;
    final ticket = ++generation;
    final requestedPage = targetPage ?? page;
    setState(() {
      loading = true;
      error = null;
      selected.clear();
    });
    try {
      final response = await api.getOrders(
        queryParameters: {
          ...filters.query(page: requestedPage),
          if (!receivedOptions || options) 'include_options': 1,
        },
      );
      if (!mounted || ticket != generation) return;
      final container = response['orders'] ?? response['data'];
      final paginator = orderMap(container);
      final records = orderRows(
        container is List ? container : paginator['data'],
      );
      setState(() {
        orders = records;
        metadata = {...metadata, ...response};
        if (!receivedOptions && response['allowed_filter_statuses'] is List) {
          final allowed = (response['allowed_filter_statuses'] as List)
              .map((s) => '$s')
              .toSet();
          filters.statuses = filters.statuses.where(allowed.contains).toList();
        }
        receivedOptions = true;
        page = (paginator['current_page'] as num?)?.toInt() ?? requestedPage;
        lastPage = (paginator['last_page'] as num?)?.toInt() ?? 1;
        total = (paginator['total'] as num?)?.toInt() ?? records.length;
      });
    } catch (e) {
      if (mounted && ticket == generation) {
        setState(
          () => error = e is ApiActionException
              ? e.message
              : 'Could not load orders. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted && ticket == generation) setState(() => loading = false);
    }
  }

  Future<void> applyFilters() async {
    final value = await Navigator.push<OrderRegisterFilters>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderRegisterFilterScreen(
          api: api,
          filters: filters,
          metadata: metadata,
          can: can,
        ),
      ),
    );
    if (value == null || !mounted) return;
    setState(() => filters = value);
    await load(targetPage: 1, options: true);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> message(String title, String text) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: SelectableText(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<bool> confirm(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;
  Future<Map<String, dynamic>> fresh(String id) async {
    final response = await api.orderWorkspaceRequest('/orders/$id');
    final record = orderMap(response['order']);
    if (record['id'] == null) {
      throw const ApiActionException('Could not retrieve the current order.');
    }
    return record;
  }

  Future<void> saveDocument(
    String path,
    String filename, {
    String method = 'GET',
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    final bytes = await api.downloadOrderFile(
      path,
      method: method,
      query: query,
      data: data,
    );
    if (!mounted) return;
    final file = await FilePicker.saveFile(
      fileName: filename,
      bytes: bytes,
      mimeType: filename.endsWith('.pdf') ? 'application/pdf' : 'text/csv',
      dialogTitle: 'Save order document',
    );
    if (file != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Order document saved.')));
    }
  }

  Future<void> runAction(String action, Map<String, dynamic> row) async {
    final id = '${row['id']}';
    if (updating.contains(id) || transferBusy || !can('orders.view')) return;
    if (action == 'view') {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => OrderDetailScreen(
            api: api,
            id: id,
            can: can,
            onAction: runAction,
          ),
        ),
      );
      if (mounted) await load();
      return;
    }
    if (action == 'items') {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text('${row['order_no']} · Products')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [OrderProducts(order: row)],
            ),
          ),
        ),
      );
      return;
    }
    setState(() => updating.add(id));
    try {
      final order = await fresh(id);
      if (!mounted) return;
      if (!OrderRegisterPolicy.actions(order, can).contains(action)) {
        throw const ApiActionException(
          'This action is no longer available. Refresh the order.',
        );
      }
      if (action == 'edit') {
        final customer = int.tryParse('${order['party_id']}');
        if (customer == null) {
          throw const ApiActionException(
            'This order has no available customer.',
          );
        }
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => OrderEntryScreen(
              customerId: customer,
              orderId: int.parse(id),
              api: api,
            ),
          ),
        );
      } else if (['invoice-pdf', 'cod-pdf'].contains(action)) {
        await saveDocument(
          '/orders/$id/$action',
          '${action == 'invoice-pdf' ? 'invoice' : 'cod'}-$id.pdf',
        );
      } else if (action == 'shipping-label') {
        final response = await api.orderWorkspaceRequest(
          '/orders/$id/shipping-label',
        );
        final uri = Uri.tryParse('${response['url']}');
        if (uri == null ||
            !['http', 'https'].contains(uri.scheme) ||
            !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw const ApiActionException('Could not open the shipping label.');
        }
      } else if (action == 'receipt') {
        final response = await api.orderWorkspaceRequest('/orders/$id/receipt');
        if (mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Order receipt')),
                body: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    OrderRecordDetails(record: orderMap(response['data'])),
                  ],
                ),
              ),
            ),
          );
        }
      } else {
        if (action == 'confirm' &&
            (OrderRegisterPolicy.status(order) == 'unfulfillable' ||
                orderFlag(order['is_unfulfillable']))) {
          throw const ApiActionException(
            'This order contains insufficient stock in its assigned warehouse. Review the products or warehouse before confirming.',
          );
        }
        Map<String, dynamic>? payload = {};
        if ([
          'confirm',
          'ship',
          'deliver',
          'cancel',
          'return',
          'revert-status',
          'edit-shipment',
        ].contains(action)) {
          payload = await Navigator.push<Map<String, dynamic>>(
            context,
            MaterialPageRoute(
              builder: (_) => OrderActionForm(
                action: action,
                order: order,
                metadata: metadata,
                userName: orderText(
                  context.read<AuthProvider>().user?['name'],
                  '',
                ),
              ),
            ),
          );
          if (payload == null || !mounted) return;
        }
        if (!await confirm(
          OrderRegisterPolicy.actionLabels[action] ?? orderLabel(action),
          'Update ${orderText(order['order_no'])}? Stock reservations, shipments or invoices may change with this action.',
        )) {
          return;
        }
        final String path;
        String method = 'POST';
        if (action == 'return') {
          path = '/returns';
        } else if (action == 'edit-shipment') {
          path =
              '/shipping/shipments/${orderRows(order['shipments']).first['id']}';
          method = 'PATCH';
        } else {
          path = '/orders/$id/$action';
        }
        final response = await api.orderWorkspaceRequest(
          path,
          data: payload,
          method: method,
        );
        if (mounted) {
          await message(
            'Order updated',
            orderText(
              response is Map ? response['message'] : null,
              'Order updated successfully.',
            ),
          );
        }
        if (action == 'generate-invoice' && can('orders.invoice_pdf')) {
          await saveDocument('/orders/$id/invoice-pdf', 'invoice-$id.pdf');
        }
      }
      if (mounted) await load();
    } catch (e) {
      if (mounted) {
        await message(
          'Order action not completed',
          e is ApiActionException
              ? e.message
              : 'Could not complete this action. Refresh and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => updating.remove(id));
    }
  }

  List<Map<String, dynamic>> get selectedOrders =>
      orders.where((o) => selected.contains('${o['id']}')).toList();
  List<String> get bulkActions {
    if (selected.isEmpty) return [];
    final actions = <String>[];
    if (can('orders.bulk_status')) {
      for (final target in [
        'confirmed',
        'processing',
        'ready_to_ship',
        'dispatched',
        'delivered',
        'cancelled',
      ]) {
        if (can('orders.bulk_status.$target') &&
            (target != 'delivered' || can('orders.deliver')) &&
            (target != 'cancelled' || can('orders.bulk_cancel')) &&
            OrderRegisterPolicy.eligibleBulk(
              selectedOrders,
              target,
            ).isNotEmpty) {
          actions.add(target);
        }
      }
    }
    if (can('orders.bulk_return') &&
        !selectedOrders.any((o) => o['status'] == 'delivered') &&
        OrderRegisterPolicy.eligibleBulk(selectedOrders, 'return').isNotEmpty) {
      actions.add('return');
    }
    if (can('orders.export')) actions.add('export');
    if (can('orders.bulk_print') &&
        OrderRegisterPolicy.eligibleBulk(selectedOrders, 'print').isNotEmpty) {
      actions.addAll(['print-invoice', 'print-cod']);
    }
    if (can('orders.generate_invoice') &&
        OrderRegisterPolicy.eligibleBulk(selectedOrders, 'print').isNotEmpty) {
      actions.add('generate-invoices');
    }
    return actions;
  }

  Future<void> bulk(String action) async {
    if (transferBusy || loading || !bulkActions.contains(action)) return;
    setState(() => transferBusy = true);
    try {
      if (action == 'export') {
        await saveDocument(
          '/orders/export-selected',
          'selected-orders.csv',
          method: 'POST',
          data: {'ids': selected.toList()},
        );
        return;
      }
      final document =
          action.startsWith('print-') || action == 'generate-invoices';
      final eligible = OrderRegisterPolicy.eligibleBulk(
        selectedOrders,
        document ? 'print' : action,
      );
      final ids = eligible.map((o) => o['id']).toList();
      Map<String, dynamic> payload = {'order_ids': ids};
      if (action == 'return') {
        final fields = await Navigator.push<Map<String, dynamic>>(
          context,
          MaterialPageRoute(
            builder: (_) => OrderActionForm(
              action: 'return-bulk',
              order: {'order_no': '${ids.length} selected orders'},
              metadata: metadata,
            ),
          ),
        );
        if (fields == null || !mounted) return;
        payload.addAll(fields);
      }
      if (!mounted ||
          !await confirm(
            'Confirm bulk ${orderLabel(action)}',
            'Apply to ${ids.length} eligible orders? ${selected.length - ids.length} ineligible selections will be excluded.${action == 'ready_to_ship' ? ' Top-priority mapped carriers and providers will be assigned automatically.' : ''}',
          )) {
        return;
      }
      if (action.startsWith('print-')) {
        final type = action.substring(6);
        await saveDocument(
          '/orders/bulk-print',
          'bulk-$type.pdf',
          query: {'order_ids': ids, 'type': type},
        );
        return;
      }
      final path = action == 'return'
          ? '/orders/bulk-return'
          : action == 'generate-invoices'
          ? '/orders/bulk-generate-invoices'
          : '/orders/bulk-status';
      if (!['return', 'generate-invoices'].contains(action)) {
        payload['status'] = action;
      }
      final response = await api.orderWorkspaceRequest(path, data: payload);
      if (mounted) {
        await message(
          'Bulk update result',
          orderText(response['message'], 'Bulk update completed.'),
        );
      }
      if (mounted) await load();
    } catch (e) {
      if (mounted) {
        await message(
          'Bulk action not completed',
          e is ApiActionException
              ? e.message
              : 'Could not complete this bulk action. Retry.',
        );
      }
    } finally {
      if (mounted) setState(() => transferBusy = false);
    }
  }

  Future<void> toolbarAction(String action) async {
    if (transferBusy) return;
    if (action.startsWith('import-')) {
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              OrderImportScreen(api: api, type: action.substring(7)),
        ),
      );
      if (changed == true && mounted) await load();
      return;
    }
    setState(() => transferBusy = true);
    try {
      if (action == 'export') {
        await saveDocument(
          '/orders/export',
          'orders-export.csv',
          query: filters.query()
            ..remove('page')
            ..remove('limit'),
        );
      } else {
        final parts = action.split(':');
        await saveDocument(
          '/orders/import-${parts[0]}-template',
          '${parts[0]}-${parts[1]}-template.csv',
          query: {'identifier': parts[1]},
        );
      }
    } catch (e) {
      if (mounted) {
        await message(
          'File action not completed',
          e is ApiActionException
              ? e.message
              : 'Could not complete this file action. Retry.',
        );
      }
    } finally {
      if (mounted) setState(() => transferBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = context.watch<AuthProvider>().can('orders.view');
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: true,
        title: const Text('Manage orders'),
        actions: [
          IconButton(
            onPressed: loading || !view ? null : () => load(options: true),
            tooltip: 'Refresh orders',
            icon: const Icon(Icons.refresh),
          ),
          if (view)
            PopupMenuButton<String>(
              tooltip: 'Order files',
              enabled: !transferBusy,
              onSelected: toolbarAction,
              itemBuilder: (_) => [
                if (can('orders.export'))
                  const PopupMenuItem(
                    value: 'export',
                    child: Text('Export filtered orders'),
                  ),
                for (final type in ['deliver', 'return'])
                  if (can('orders.$type')) ...[
                    PopupMenuItem(
                      value: 'import-$type',
                      child: Text(
                        'Import ${type == 'deliver' ? 'deliveries' : 'returns'} CSV',
                      ),
                    ),
                    PopupMenuItem(
                      value: '$type:order_no',
                      child: Text(
                        '${orderLabel(type)} template · Order number',
                      ),
                    ),
                    PopupMenuItem(
                      value: '$type:tracking_id',
                      child: Text('${orderLabel(type)} template · Tracking ID'),
                    ),
                  ],
              ],
            ),
        ],
      ),
      drawer: widget.isRoot ? const AppDrawer() : null,
      body: !view
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('You do not have permission to view orders.'),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => load(options: true),
              child: WorkspaceBody(
                child: ListView(
                  controller: scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(
                    MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
                  ),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF302454), Color(0xFF6550AF)],
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ORDER WORKSPACE',
                            style: TextStyle(
                              color: Color(0xFFD8CCFF),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.3,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Every order.\nOne clear view.',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 28,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '$total matching orders · ${orderMoney(orderMap(metadata['stats'])['total_amount'])}',
                            style: const TextStyle(color: Colors.white),
                          ),
                          if (can('orders.create'))
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppTheme.primaryDark,
                                ),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => const CustomersScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.add),
                                label: const Text('New order'),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    OrderPanel(
                      title: 'Order register',
                      icon: Icons.search,
                      child: Column(
                        children: [
                          TextField(
                            controller: search,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              labelText: 'Search orders',
                              hintText: 'Order, customer, phone or tracking ID',
                            ),
                            onChanged: (v) {
                              generation++;
                              setState(() => loading = true);
                              filters.search = v;
                              debounce?.cancel();
                              debounce = Timer(
                                const Duration(milliseconds: 400),
                                () => load(targetPage: 1),
                              );
                            },
                            onSubmitted: (v) {
                              filters.search = v;
                              load(targetPage: 1);
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: loading || transferBusy
                                      ? null
                                      : applyFilters,
                                  icon: const Icon(Icons.tune),
                                  label: const Text('Filters & sort'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              IconButton(
                                tooltip: 'Reset filters',
                                onPressed: loading || transferBusy
                                    ? null
                                    : () {
                                        search.clear();
                                        setState(
                                          () =>
                                              filters = OrderRegisterFilters(),
                                        );
                                        load(targetPage: 1, options: true);
                                      },
                                icon: const Icon(Icons.restart_alt),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${filters.statuses.length} statuses · ${filters.date == 'all'
                                  ? 'All dates'
                                  : filters.date == 'custom'
                                  ? 'Custom dates'
                                  : filters.date == '30d'
                                  ? 'Last 30 days'
                                  : orderLabel(filters.date)} · ${filters.limit} per page',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    OrderRegisterAnalytics(
                      metadata: metadata,
                      onStatus: (status) {
                        setState(() => filters.statuses = [status]);
                        load(targetPage: 1);
                      },
                    ),
                    const SizedBox(height: 12),
                    if (loading) const LinearProgressIndicator(),
                    if (transferBusy)
                      const Text('Order file or bulk action in progress…'),
                    if (error != null)
                      OrderPanel(
                        title: 'Orders could not be loaded',
                        icon: Icons.cloud_off_outlined,
                        child: Column(
                          children: [
                            Text(error!),
                            TextButton(
                              onPressed: () => load(),
                              child: const Text('Retry loading orders'),
                            ),
                          ],
                        ),
                      )
                    else if (!loading) ...[
                      if (orders.isEmpty)
                        const OrderPanel(
                          title: 'No matching orders',
                          icon: Icons.inbox_outlined,
                          child: Text(
                            'Try changing the search, status or date filters.',
                          ),
                        ),
                      if (orders.isNotEmpty) ...[
                        Row(
                          children: [
                            Checkbox(
                              value: selected.length == orders.length,
                              onChanged: transferBusy
                                  ? null
                                  : (v) => setState(() {
                                      selected.clear();
                                      if (v == true) {
                                        selected.addAll(
                                          orders.map((o) => '${o['id']}'),
                                        );
                                      }
                                    }),
                            ),
                            Expanded(
                              child: Text(
                                selected.isEmpty
                                    ? 'Select orders on this page'
                                    : '${selected.length} selected on this page',
                              ),
                            ),
                            if (selected.isNotEmpty)
                              TextButton(
                                onPressed: () => setState(selected.clear),
                                child: const Text('Clear'),
                              ),
                          ],
                        ),
                        if (selected.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final action in bulkActions)
                                  OutlinedButton(
                                    onPressed: transferBusy
                                        ? null
                                        : () => bulk(action),
                                    child: Text(
                                      action == 'export'
                                          ? 'Export selected'
                                          : action == 'return'
                                          ? 'Request returns'
                                          : action == 'print-invoice'
                                          ? 'Print invoices'
                                          : action == 'print-cod'
                                          ? 'Print COD'
                                          : orderLabel(action),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        for (final order in orders)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: OrderRegisterCard(
                              order: order,
                              selected: selected.contains('${order['id']}'),
                              onSelect: (v) => setState(
                                () => v
                                    ? selected.add('${order['id']}')
                                    : selected.remove('${order['id']}'),
                              ),
                              actions: OrderRegisterPolicy.actions(order, can),
                              onAction: (action) => runAction(action, order),
                              busy:
                                  transferBusy ||
                                  updating.contains('${order['id']}'),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Page $page of $lastPage · $total results',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: page > 1 && !transferBusy
                                  ? () {
                                      load(targetPage: page - 1);
                                      if (scroll.hasClients) scroll.jumpTo(0);
                                    }
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                              label: const Text('Previous'),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                              onPressed: page < lastPage && !transferBusy
                                  ? () {
                                      load(targetPage: page + 1);
                                      if (scroll.hasClients) scroll.jumpTo(0);
                                    }
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                              label: const Text('Next'),
                            ),
                          ],
                        ),
                      ],
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}
