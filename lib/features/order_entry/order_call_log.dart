import 'order_lookup_picker.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';

class OrderCallLog extends StatefulWidget {
  const OrderCallLog({super.key, required this.api, required this.customerId});
  final ApiService api;
  final int customerId;
  @override
  State<OrderCallLog> createState() => _OrderCallLogState();
}

class _OrderCallLogState extends State<OrderCallLog> {
  final notes = TextEditingController();
  final tags = <List<Map>>[[], [], []];
  final selected = <String?>[null, null, null];
  final meta = <String, dynamic>{};
  List<Map> fields = [];
  bool busy = true;
  String? error;
  List<Map> maps(dynamic data) =>
      data is List ? data.whereType<Map>().toList() : [];
  @override
  void initState() {
    super.initState();
    fetch(0);
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> fetch(int level) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await widget.api.orderWorkspaceRequest(
        '/call-tags',
        query: {
          'level': level + 1,
          if (level > 0) 'parent_id': selected[level - 1],
        },
      );
      if (!mounted) return;
      setState(() => tags[level] = maps(data));
      if (level == 2) {
        final data = await widget.api.orderWorkspaceRequest(
          '/call-tags/${selected[1]}/form',
        );
        if (mounted) setState(() => fields = maps(data));
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (selected[0] == null || selected[1] == null) {
      setState(() => error = 'Select a category and subject.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.orderWorkspaceRequest(
        '/call-logs',
        data: {
          'customer_id': widget.customerId,
          'tag_l1_id': selected[0],
          'tag_l2_id': selected[1],
          'tag_l3_id': selected[2],
          'notes': notes.text,
          'direction': 'outbound',
          'meta': meta,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          busy = false;
        });
      }
    }
  }

  List<String> fieldOptions(Map field) {
    dynamic value = field['options'];
    if (value is String) {
      try {
        value = jsonDecode(value);
      } catch (_) {
        value = [];
      }
    }
    return value is List ? value.map((v) => '$v').toList() : [];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Record customer call')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (busy) const LinearProgressIndicator(),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: DropdownButtonFormField<String>(
              key: ValueKey('$i-${selected.take(i).join()}'),
              initialValue: selected[i],
              isExpanded: true,
              decoration: InputDecoration(
                labelText: ['Category', 'Subject', 'Outcome'][i],
              ),
              items: tags[i]
                  .map(
                    (tag) => DropdownMenuItem(
                      value: '${tag['id']}',
                      child: Text('${tag['name']}'),
                    ),
                  )
                  .toList(),
              onChanged: busy
                  ? null
                  : (v) {
                      setState(() {
                        selected[i] = v;
                        for (var j = i + 1; j < 3; j++) {
                          selected[j] = null;
                          tags[j] = [];
                        }
                        if (i < 2) {
                          fields = [];
                          meta.clear();
                        }
                      });
                      if (i < 2) fetch(i + 1);
                    },
            ),
          ),
        ...fields.map((field) {
          final name = '${field['name']}';
          final label =
              '${field['label']}${field['is_required'] == true || field['is_required'] == 1 ? ' *' : ''}';
          final type = '${field['type']}';
          if (type == 'select') {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: DropdownButtonFormField<String>(
                decoration: InputDecoration(labelText: label),
                items: fieldOptions(field)
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => meta[name] = v,
              ),
            );
          }
          final multiple = [
            'multi_select',
            'product_search',
            'agent_search',
          ].contains(type);
          if (type == 'multi_select') {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                Wrap(
                  spacing: 8,
                  children: fieldOptions(field)
                      .map(
                        (v) => FilterChip(
                          label: Text(v),
                          selected: (meta[name] as List? ?? []).contains(v),
                          onSelected: (checked) => setState(() {
                            final values = List<String>.from(
                              meta[name] as List? ?? [],
                            );
                            checked ? values.add(v) : values.remove(v);
                            meta[name] = values;
                          }),
                        ),
                      )
                      .toList(),
                ),
              ],
            );
          }
          if (['product_search', 'agent_search'].contains(type)) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(label),
              subtitle: Text((meta[name] as List? ?? []).join(', ')),
              trailing: const Icon(Icons.search),
              onTap: () async {
                final values = await Navigator.push<List<String>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderLookupPicker(
                      api: widget.api,
                      products: type == 'product_search',
                      selected: List<String>.from(meta[name] as List? ?? []),
                    ),
                  ),
                );
                if (mounted && values != null) {
                  setState(() => meta[name] = values);
                }
              },
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: TextFormField(
              key: ValueKey('${selected[1]}-$name'),
              decoration: InputDecoration(
                labelText: label,
                helperText: multiple
                    ? 'Separate names with commas'
                    : ['date', 'datetime-local'].contains(type)
                    ? 'YYYY-MM-DD${type == 'datetime-local' ? ' HH:mm' : ''}'
                    : null,
              ),
              keyboardType: type == 'number'
                  ? TextInputType.number
                  : TextInputType.text,
              onChanged: (v) => meta[name] = multiple
                  ? v
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList()
                  : v,
            ),
          );
        }),
        TextField(
          controller: notes,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Notes'),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Save call log'),
        ),
      ],
    ),
  );
}
