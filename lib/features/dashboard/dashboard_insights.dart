import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class DashboardInsights extends StatefulWidget {
  const DashboardInsights({
    super.key,
    required this.data,
    required this.statuses,
  });
  final Map<String, dynamic> data;
  final Map statuses;
  @override
  State<DashboardInsights> createState() => _DashboardInsightsState();
}

class _DashboardInsightsState extends State<DashboardInsights> {
  String window = '7';
  List<Map> rows(dynamic value) =>
      value is List ? value.whereType<Map>().toList() : [];
  double number(dynamic value) => double.tryParse('$value') ?? 0;
  Widget card(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final daily = rows(
      widget.data['revenue_daily_90'] ?? widget.data['revenue_daily'],
    );
    final series = window == 'monthly'
        ? rows(widget.data['revenue_monthly'])
        : daily.skip(math.max(0, daily.length - int.parse(window))).toList();
    final report = widget.data['orderValueReport'] as Map? ?? {};
    final totals = report['totals'] as Map? ?? {};
    final values = series.map((r) => number(r['revenue'])).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card('Revenue trend', [
          DropdownButtonFormField<String>(
            initialValue: window,
            decoration: const InputDecoration(labelText: 'Chart period'),
            items: ['7', '30', '90', 'monthly']
                .map(
                  (v) => DropdownMenuItem(
                    value: v,
                    child: Text(
                      v == 'monthly' ? 'Last 12 months' : 'Last $v days',
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => window = v);
            },
          ),
          const SizedBox(height: 20),
          if (series.isEmpty)
            const Text('No revenue data available')
          else ...[
            Text(
              '₹${values.fold<double>(0, (a, b) => a + b).toStringAsFixed(2)}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: CustomPaint(
                painter: RevenuePainter(values, AppTheme.primary),
                child: const SizedBox.expand(),
              ),
            ),
            Row(
              children: [
                Expanded(child: Text('${series.first['month']}')),
                Text('${series.last['month']}'),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('View chart values'),
              children: series
                  .map(
                    (r) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${r['month']}'),
                      trailing: Text(
                        '₹${number(r['revenue']).toStringAsFixed(2)}',
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ]),
        card(
          'Order status',
          widget.statuses.isEmpty
              ? [const Text('No order status data')]
              : widget.statuses.entries
                    .map(
                      (e) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${e.key}'.replaceAll('_', ' ')),
                        trailing: Text('${e.value}'),
                      ),
                    )
                    .toList(),
        ),
        card(
          'Sales by location',
          rows(widget.data['salesByLocation']).isEmpty
              ? [const Text('No location sales available')]
              : rows(widget.data['salesByLocation'])
                    .map(
                      (r) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${r['name']}'),
                        subtitle: Text('${r['orders']} orders'),
                        trailing: Text(
                          '₹${number(r['value']).toStringAsFixed(2)}',
                        ),
                      ),
                    )
                    .toList(),
        ),
        card('Customer growth • Last 30 days', [
          Text(
            '${rows(widget.data['users']).fold<double>(0, (a, r) => a + number(r['newUsers'])).toInt()} new customers',
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 100,
            child: CustomPaint(
              painter: RevenuePainter(
                rows(widget.data['users'])
                    .map((r) => number(r['newUsers']))
                    .toList(),
                AppTheme.success,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ]),
        if (totals.isNotEmpty)
          card('Order value report', [
            ...totals.entries.map(
              (e) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${e.key}'.replaceAll('_', ' ')),
                trailing: Text(
                  e.key == 'orders'
                      ? '${e.value}'
                      : '₹${number(e.value).toStringAsFixed(2)}',
                ),
              ),
            ),
            for (final key in ['states', 'offices', 'statuses'])
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('By $key'),
                children: rows(report[key])
                    .map(
                      (r) => ExpansionTile(
                        title: Text('${r['name']}'),
                        subtitle: Text(
                          '${r['orders']} orders • Booked ₹${number(r['booked']).toStringAsFixed(2)}',
                        ),
                        children: r.entries
                            .where(
                              (e) => !['id', 'name', 'orders'].contains(e.key),
                            )
                            .map(
                              (e) => ListTile(
                                title: Text('${e.key}'),
                                trailing: Text(
                                  '₹${number(e.value).toStringAsFixed(2)}',
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    )
                    .toList(),
              ),
          ]),
      ],
    );
  }
}

class RevenuePainter extends CustomPainter {
  RevenuePainter(this.values, this.color);
  final List<double> values;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maximum = math.max(1.0, values.reduce(math.max));
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : i / (values.length - 1) * size.width;
      final y = size.height - 4 - values[i] / maximum * (size.height - 8);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawLine(
      Offset(0, size.height - 2),
      Offset(size.width, size.height - 2),
      Paint()..color = AppTheme.border,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant RevenuePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
