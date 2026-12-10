import 'package:flutter/material.dart';

import '../../components/workspace/workspace_body.dart';
import '../../services/api_service.dart';

class OrderComplaintScreen extends StatefulWidget {
  const OrderComplaintScreen({
    super.key,
    required this.api,
    required this.order,
  });
  final ApiService api;
  final Map<String, dynamic> order;
  @override
  State<OrderComplaintScreen> createState() => _OrderComplaintScreenState();
}

class _OrderComplaintScreenState extends State<OrderComplaintScreen> {
  final subject = TextEditingController(),
      description = TextEditingController();
  String category = 'other', priority = 'medium';
  String? assigned;
  bool entireOrder = true, busy = false;
  String? error;
  List<Map> users = [], complaints = [];
  final selected = <int>{};
  List<Map> rows(dynamic data) =>
      data is List ? data.whereType<Map>().toList() : [];
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    subject.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await widget.api.orderWorkspaceRequest(
        '/complaints',
        query: {'order_id': widget.order['id']},
      );
      if (!mounted) return;
      setState(() {
        users = rows(data['assignable_users']);
        complaints = rows(
          data['complaints'] is Map
              ? data['complaints']['data']
              : data['complaints'],
        );
      });
    } catch (e) {
      if (mounted) setState(() => error = 'Complaint history unavailable: $e');
    }
  }

  Future<void> save() async {
    if (subject.text.trim().isEmpty ||
        description.text.trim().isEmpty ||
        (!entireOrder && selected.isEmpty)) {
      setState(
        () => error =
            'Enter a subject and description, and select affected products.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.orderWorkspaceRequest(
        '/complaints',
        data: {
          'order_no': widget.order['order_no'],
          'customer_id': widget.order['party_id'],
          'category': category,
          'priority': priority,
          'subject': subject.text.trim(),
          'description': description.text.trim(),
          'product_ids': entireOrder ? [] : selected.toList(),
          if (assigned != null) 'assigned_to': assigned,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Complaint recorded successfully')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          busy = false;
        });
      }
    }
  }

  Widget select(
    String label,
    String value,
    List<String> values,
    ValueChanged<String?> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: values
          .map(
            (v) =>
                DropdownMenuItem(value: v, child: Text(v.replaceAll('_', ' '))),
          )
          .toList(),
      onChanged: change,
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Complaint • ${widget.order['order_no']}')),
    body: AbsorbPointer(
      absorbing: busy,
      child: WorkspaceBody(
        maxWidth: 800,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (complaints.isNotEmpty)
              ExpansionTile(
                title: Text('Existing complaints (${complaints.length})'),
                children: complaints
                    .map(
                      (c) => ListTile(
                        title: Text('${c['subject']}'),
                        subtitle: Text('${c['status']} • ${c['description']}'),
                      ),
                    )
                    .toList(),
              ),
            select('Category', category, [
              'other',
              'delivery_delay',
              'damaged_item',
              'missing_item',
              'wrong_item',
              'payment_issue',
              'poor_service',
            ], (v) => setState(() => category = v!)),
            select('Priority', priority, [
              'low',
              'medium',
              'high',
              'urgent',
            ], (v) => setState(() => priority = v!)),
            if (users.isNotEmpty)
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Assign to (optional)',
                ),
                items: users
                    .map(
                      (u) => DropdownMenuItem(
                        value: '${u['id']}',
                        child: Text('${u['name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => assigned = v,
              ),
            const SizedBox(height: 16),
            TextField(
              controller: subject,
              maxLength: 255,
              decoration: const InputDecoration(labelText: 'Subject'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: description,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Entire order'),
              value: entireOrder,
              onChanged: (v) => setState(() {
                entireOrder = v;
                selected.clear();
              }),
            ),
            if (!entireOrder)
              ...rows(widget.order['items']).map(
                (item) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${item['product']?['name'] ?? 'Item #${item['id']}'}',
                  ),
                  value: selected.contains(item['id']),
                  onChanged: (checked) => setState(() {
                    checked == true
                        ? selected.add(item['id'] as int)
                        : selected.remove(item['id']);
                  }),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(busy ? 'Saving…' : 'Raise complaint'),
            ),
          ],
        ),
      ),
    ),
  );
}
