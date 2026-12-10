import 'package:flutter/material.dart';

import '../../components/workspace/workspace_body.dart';
import '../../services/api_service.dart';

String tripCustomerName(Map record) {
  final name = [
    record['firstname'],
    record['middlename'],
    record['lastname'],
  ].where((v) => v != null && '$v'.trim().isNotEmpty).join(' ');
  return name.isNotEmpty ? name : '${record['company_name'] ?? 'Customer'}';
}

class TripCustomerPicker extends StatefulWidget {
  const TripCustomerPicker({
    super.key,
    required this.api,
    required this.selected,
  });
  final ApiService api;
  final Map<String, Map> selected;
  @override
  State<TripCustomerPicker> createState() => _TripCustomerPickerState();
}

class _TripCustomerPickerState extends State<TripCustomerPicker> {
  late final selected = Map<String, Map>.from(widget.selected);
  final search = TextEditingController();
  List<Map> rows = [];
  int page = 1, last = 1, generation = 0;
  bool loading = true;
  String type = '';
  String? error;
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
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.api.getTripCustomers(
        page: page,
        search: search.text.trim(),
        type: type,
      );
      if (!mounted || request != generation) return;
      setState(() {
        rows = (data['data'] as List).cast<Map>();
        last = (data['last_page'] as num?)?.toInt() ?? 1;
      });
    } catch (_) {
      if (mounted && request == generation) {
        setState(
          () => error = 'Could not load customers. Check your connection and permissions.',
        );
      }
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  void select(Map row, bool checked) {
    final id = '${row['id']}';
    if (checked && selected.length >= 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can select up to 100 customers.')),
      );
      return;
    }
    setState(() {
      if (checked) {
        selected[id] = row;
      } else {
        selected.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Plan customer visits')),
    body: WorkspaceBody(
      maxWidth: 800,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: search,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Name, phone, business or party code',
                  ),
                  onSubmitted: (_) {
                    page = 1;
                    load();
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['', 'individual', 'business']
                      .map(
                        (value) => ChoiceChip(
                          label: Text(
                            value.isEmpty
                                ? 'All'
                                : value == 'business'
                                ? 'Businesses'
                                : 'Individuals',
                          ),
                          selected: type == value,
                          onSelected: loading
                              ? null
                              : (_) {
                                  type = value;
                                  page = 1;
                                  load();
                                },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          Expanded(
            child: error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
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
                : ListView(
                    children: [
                      if (rows.isEmpty && !loading)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('No customers match your search.'),
                        ),
                      for (final row in rows)
                        CheckboxListTile(
                          value: selected.containsKey('${row['id']}'),
                          onChanged: (v) => select(row, v ?? false),
                          title: Text(
                            tripCustomerName(row),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            [
                                  row['company_name'],
                                  row['party_code'],
                                  row['phone'],
                                ]
                                .where((v) => v != null && '$v'.isNotEmpty)
                                .join(' · '),
                          ),
                        ),
                    ],
                  ),
          ),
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
              Text('$page / $last'),
              IconButton(
                onPressed: loading || page >= last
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
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: () => Navigator.pop(context, selected),
          child: Text('Use ${selected.length} selected customers'),
        ),
      ),
    ),
  );
}
