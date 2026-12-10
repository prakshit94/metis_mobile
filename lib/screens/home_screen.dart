import '../features/order_entry/order_entry_screen.dart';
import '../features/dashboard/dashboard_insights.dart';

import 'package:flutter/material.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_drawer.dart';
import 'customers_screen.dart';
import 'orders_screen.dart';
import '../features/tracking/tracking_screen.dart';

class HomeScreen extends StatefulWidget {
  final Function(int)? onNavigate;
  const HomeScreen({super.key, this.onNavigate, this.apiService});
  final ApiService? apiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = true;
  Map<String, dynamic> _dashboardData = {};
  String? _dashboardError;
  String _period = 'today';
  DateTimeRange? _customPeriod;
  int _dashboardGeneration = 0;

  @override
  void initState() {
    super.initState();
    _fetchDashboardData();
  }

  Future<void> _fetchDashboardData() async {
    final generation = ++_dashboardGeneration;
    if (mounted) setState(() => _isLoading = true);
    try {
      final api = widget.apiService ?? ApiService();
      final data = _period == 'today'
          ? await api.getDashboardData()
          : await api.getDashboardForPeriod(
              _period,
              from: _customPeriod?.start.toIso8601String().split('T').first,
              to: _customPeriod?.end.toIso8601String().split('T').first,
            );
      if (!mounted || generation != _dashboardGeneration) return;
      setState(() {
        _dashboardData = data;
        _dashboardError = null;
      });
    } catch (_) {
      if (mounted && generation == _dashboardGeneration) {
        setState(
          () => _dashboardError = 'Could not refresh your dashboard. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted && generation == _dashboardGeneration) {
        setState(() => _isLoading = false);
      }
    }
  }

  Map<String, dynamic> get _dashboard {
    final nested = _dashboardData['dashboardData'];
    return nested is Map ? Map<String, dynamic>.from(nested) : _dashboardData;
  }

  Map<String, dynamic> get _metrics {
    final source = _dashboardData['metrics'] ?? _dashboard['metrics'];
    return source is Map ? Map<String, dynamic>.from(source) : {};
  }

  String _displayValue(dynamic value, {String fallback = '0'}) =>
      value == null || value.toString().trim().isEmpty
      ? fallback
      : value.toString();

  String _statusText(dynamic status, {String fallback = 'Pending'}) {
    if (status is Map) {
      return _displayValue(
        status['text'] ?? status['label'],
        fallback: fallback,
      );
    }
    return _displayValue(status, fallback: fallback);
  }

  void _openOrders() {
    if (widget.onNavigate != null) {
      widget.onNavigate!(3);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const OrdersScreen()),
      );
    }
  }

  Widget _sectionHeading(
    String title, {
    String? action,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action)),
      ],
    );
  }

  Widget _metricCard(String title, String value, IconData icon, Color color) =>
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(height: 12),
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              SizedBox(
                height: 28,
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _metricGrid(List<Widget> cards) => LayoutBuilder(
    builder: (context, bounds) {
      final columns = bounds.maxWidth >= 900 ? 4 : 2;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: cards
            .map(
              (card) => SizedBox(
                width: (bounds.maxWidth - (columns - 1) * 12) / columns,
                child: card,
              ),
            )
            .toList(),
      );
    },
  );

  Widget _orderCard(Map<String, dynamic> order, {bool future = false}) {
    final customerName = _displayValue(
      order['customer'] ?? order['customer_name'],
      fallback: 'Customer not provided',
    );
    final orderId = _displayValue(
      order['order_no'] ?? order['order_number'] ?? order['id'],
      fallback: 'Order',
    );
    final amount = _displayValue(
      order['amount'] ?? order['net_amount'],
      fallback: '₹0',
    );
    final status = _statusText(
      order['status'],
      fallback: future ? 'Scheduled' : 'Pending',
    );
    final normalizedStatus = status.toLowerCase();
    final accent =
        ['completed', 'delivered', 'approved'].contains(normalizedStatus)
        ? AppTheme.success
        : ['cancelled', 'canceled', 'rejected'].contains(normalizedStatus)
        ? AppTheme.danger
        : ['pending', 'scheduled', 'processing'].contains(normalizedStatus)
        ? AppTheme.warning
        : AppTheme.primary;
    final detail = future
        ? 'Scheduled ${_displayValue(order['scheduled_for'], fallback: 'date unavailable')}'
        : order['items'] is List
        ? (order['items'] as List)
              .whereType<Map>()
              .map((item) => '${item['name']} ×${item['qty']}')
              .join(', ')
        : _displayValue(order['items'], fallback: 'Order details');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EAF0)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              future
                  ? BootstrapIcons.calendar2_check
                  : BootstrapIcons.bag_check,
              size: 20,
              color: accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  orderId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.dark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blueGrey.shade700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.blueGrey.shade500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 105),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.dark,
                  ),
                ),
                const SizedBox(height: 7),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _viewOrder(Map order) async {
    try {
      final api = widget.apiService ?? ApiService();
      final result = await api.orderWorkspaceRequest('/orders/${order['id']}');
      final record = Map<String, dynamic>.from(result['order'] as Map);
      final customerId = int.parse('${record['party_id']}');
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrderEntryScreen(
            customerId: customerId,
            initialOrderDetails: record,
            api: api,
          ),
        ),
      );
      if (mounted) await _fetchDashboardData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _dashboardOrderTile(Map order, bool future) => InkWell(
    onTap: () => _viewOrder(order),
    child: _orderCard(Map<String, dynamic>.from(order), future: future),
  );

  Widget _orderSection({
    required String title,
    required List<dynamic> orders,
    bool future = false,
  }) {
    final records = orders.whereType<Map>().toList();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeading(
              title,
              action: future ? null : 'All orders',
              onAction: future ? null : _openOrders,
            ),
            const SizedBox(height: 8),
            if (orders.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE8EAF0)),
                ),
                child: Column(
                  children: [
                    Icon(
                      BootstrapIcons.inbox,
                      size: 25,
                      color: Colors.blueGrey.shade300,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      future ? 'No scheduled orders' : 'No recent orders',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.blueGrey.shade600,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...records
                  .take(5)
                  .map((order) => _dashboardOrderTile(order, future)),
            if (records.length > 5)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Show ${records.length - 5} more orders'),
                children: records
                    .skip(5)
                    .map((order) => _dashboardOrderTile(order, future))
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user ?? {};
    final name = _displayValue(
      user['firstname'] ?? user['first_name'] ?? user['name'],
      fallback: 'there',
    ).split(' ').first;
    final metrics = _metrics;
    final recent = _dashboard['recentOrders'] is List
        ? List<dynamic>.from(_dashboard['recentOrders'])
        : <dynamic>[];
    final future = _dashboard['futureOrders'] is List
        ? List<dynamic>.from(_dashboard['futureOrders'])
        : <dynamic>[];
    final canTrack =
        auth.can('trips-use') || auth.can('trips-review-direct-reports');
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh dashboard',
            onPressed: _isLoading ? null : _fetchDashboardData,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading && _dashboardData.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchDashboardData,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1280),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.all(
                      MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
                    ),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF0EBFF), Colors.white],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(
                            color: AppTheme.primary.withAlpha(25),
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'YOUR WORKSPACE',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: AppTheme.primary,
                                    letterSpacing: 1.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Good day, $name',
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'A clear view of your customers, orders and sales.',
                            ),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const CustomersScreen(),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.person_search_outlined,
                                    size: 20,
                                  ),
                                  label: const Text(
                                    'Find customer & create order',
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _openOrders,
                                  icon: const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 20,
                                  ),
                                  label: const Text('Manage orders'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField<String>(
                        initialValue: _period,
                        key: ValueKey(_period),
                        decoration: const InputDecoration(
                          labelText: 'Dashboard period',
                          prefixIcon: Icon(Icons.date_range_outlined),
                        ),
                        items:
                            {
                                  'today': 'Today',
                                  'yesterday': 'Yesterday',
                                  'this_week': 'This week',
                                  'this_month': 'This month',
                                  'prev_month': 'Previous month',
                                  'this_year': 'This year',
                                  'last_7_days': 'Last 7 days',
                                  'last_30_days': 'Last 30 days',
                                  'custom': 'Custom range',
                                }.entries
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e.key,
                                    child: Text(e.value),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) async {
                          if (value == null) return;
                          if (value == 'custom') {
                            final range = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now(),
                              initialDateRange: _customPeriod,
                            );
                            if (range == null || !mounted) return;
                            _customPeriod = range;
                          }
                          setState(() => _period = value);
                          await _fetchDashboardData();
                        },
                      ),
                      const SizedBox(height: 16),
                      if (_isLoading) const LinearProgressIndicator(),
                      if (_dashboardError != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_dashboardError!),
                                TextButton(
                                  onPressed: _fetchDashboardData,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      _metricGrid([
                        _metricCard(
                          'Total orders',
                          _displayValue(metrics['totalOrders'], fallback: '—'),
                          Icons.shopping_bag_outlined,
                          AppTheme.primary,
                        ),
                        _metricCard(
                          'Total revenue',
                          '₹${_displayValue(metrics['totalRevenue'], fallback: '—')}',
                          Icons.currency_rupee,
                          AppTheme.success,
                        ),
                        _metricCard(
                          'Customers',
                          _displayValue(
                            metrics['totalCustomers'],
                            fallback: '—',
                          ),
                          Icons.people_outline,
                          AppTheme.info,
                        ),
                        _metricCard(
                          'Delivered',
                          _displayValue(
                            metrics['totalDelivered'],
                            fallback: '—',
                          ),
                          Icons.task_alt_outlined,
                          AppTheme.success,
                        ),
                      ]),
                      const SizedBox(height: 24),
                      _orderSection(title: 'Recent orders', orders: recent),
                      if (future.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _orderSection(
                          title: 'Scheduled orders',
                          orders: future,
                          future: true,
                        ),
                      ],
                      const SizedBox(height: 20),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ExpansionTile(
                          shape: const Border(),
                          collapsedShape: const Border(),
                          leading: const Icon(
                            Icons.insights_outlined,
                            color: AppTheme.primary,
                          ),
                          title: const Text('Performance overview'),
                          subtitle: const Text(
                            'Delivery, returns and product totals',
                          ),
                          childrenPadding: const EdgeInsets.all(16),
                          children: [
                            _metricGrid([
                              for (final entry in {
                                'Products sold': 'totalProducts',
                                'Variants sold': 'totalVariants',
                                'Returned': 'totalReturned',
                                'Delivered revenue': 'revDelivered',
                                'Returned revenue': 'revReturned',
                                'Delivered %': 'deliveredPercent',
                                'Returned %': 'returnedPercent',
                              }.entries)
                                _metricCard(
                                  entry.key,
                                  '${entry.key.contains('revenue') ? '₹' : ''}${_displayValue(metrics[entry.value], fallback: '—')}',
                                  Icons.analytics_outlined,
                                  entry.key.contains('Returned')
                                      ? AppTheme.warning
                                      : AppTheme.info,
                                ),
                            ]),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ExpansionTile(
                          shape: const Border(),
                          collapsedShape: const Border(),
                          leading: const Icon(
                            Icons.bar_chart_outlined,
                            color: AppTheme.primary,
                          ),
                          title: const Text('Sales insights & reports'),
                          subtitle: const Text(
                            'Trends, locations and financial breakdowns',
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            12,
                            0,
                            12,
                            12,
                          ),
                          children: [
                            DashboardInsights(
                              data: _dashboard,
                              statuses: _dashboardData['orderStatusRaw'] is Map
                                  ? _dashboardData['orderStatusRaw'] as Map
                                  : {},
                            ),
                          ],
                        ),
                      ),
                      if (canTrack) ...[
                        const SizedBox(height: 16),
                        Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(16),
                            leading: const Icon(
                              Icons.route_outlined,
                              color: AppTheme.primary,
                            ),
                            title: const Text('Field activity'),
                            subtitle: const Text(
                              'Trips, routes and team activity',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const TrackingScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
