import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'order_register_policy.dart';

class OrderTrendChart extends StatefulWidget {
  const OrderTrendChart({super.key, required this.points});
  final List<Map<String, dynamic>> points;
  @override
  State<OrderTrendChart> createState() => _OrderTrendChartState();
}

class _OrderTrendChartState extends State<OrderTrendChart> {
  String metric = 'orders';
  int selected = 0;
  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) return const Text('No trend data available.');
    final values = widget.points.map((p) => orderNumber(p[metric])).toList();
    final maximum = values.fold<double>(
      0,
      (max, value) => value > max ? value : max,
    );
    final index = selected.clamp(0, widget.points.length - 1);
    final point = widget.points[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: const ButtonStyle(
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12)),
          ),
          segments: const [
            ButtonSegment(value: 'orders', label: Text('Orders')),
            ButtonSegment(value: 'revenue', label: Text('Order value')),
          ],
          selected: {metric},
          onSelectionChanged: (v) => setState(() => metric = v.single),
        ),
        const SizedBox(height: 16),
        Text(
          'Maximum ${metric == 'orders' ? maximum.toStringAsFixed(0) : orderMoney(maximum)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) => Semantics(
            label:
                'Seven-day ${metric == 'orders' ? 'order count' : 'order value'} chart. Select a day for details.',
            child: GestureDetector(
              onTapDown: (details) => setState(
                () => selected = widget.points.length == 1
                    ? 0
                    : ((details.localPosition.dx / box.maxWidth) *
                              (widget.points.length - 1))
                          .round()
                          .clamp(0, widget.points.length - 1),
              ),
              child: SizedBox(
                height: 155,
                width: double.infinity,
                child: CustomPaint(
                  painter: _OrderTrendPainter(
                    values,
                    index,
                    metric == 'orders' ? AppTheme.primary : AppTheme.success,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final p in widget.points)
              Expanded(
                child: Text(
                  orderText(p['date']),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.light,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${point['date']} · ${metric == 'orders' ? '${point['orders'] ?? 0} orders' : orderMoney(point['revenue'])}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _OrderTrendPainter extends CustomPainter {
  _OrderTrendPainter(this.values, this.selected, this.color);
  final List<double> values;
  final int selected;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final max = values.fold<double>(1, (max, v) => v > max ? v : max);
    final top = 8.0, bottom = size.height - 8;
    final grid = Paint()
      ..color = AppTheme.border
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = top + (bottom - top) * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final line = Path();
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final p = Offset(
        values.length == 1
            ? size.width / 2
            : size.width * i / (values.length - 1),
        bottom - (bottom - top) * (values[i] / max).clamp(0, 1),
      );
      points.add(p);
      if (i == 0) {
        line.moveTo(p.dx, p.dy);
      } else {
        line.lineTo(p.dx, p.dy);
      }
    }
    final area = Path.from(line)
      ..lineTo(points.last.dx, bottom)
      ..lineTo(points.first.dx, bottom)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withAlpha(20));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        i == selected ? 5 : 3,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrderTrendPainter oldDelegate) => true;
}
