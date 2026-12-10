import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';

class OrderLookupPicker extends StatefulWidget {
  const OrderLookupPicker({
    super.key,
    required this.api,
    required this.products,
    required this.selected,
  });
  final ApiService api;
  final bool products;
  final List<String> selected;
  @override
  State<OrderLookupPicker> createState() => _OrderLookupPickerState();
}

class _OrderLookupPickerState extends State<OrderLookupPicker> {
  late final selected = widget.selected.toSet();
  List<Map> records = [];
  Timer? timer;
  bool loading = true;
  int generation = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    search('');
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> search(String query) async {
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.api.orderWorkspaceRequest(
        widget.products ? '/products-search-api' : '/chat/users',
        query: {'q': query, 'perPage': 30},
      );
      final rows = data is List ? data : data['data'];
      if (mounted && request == generation) {
        setState(() => records = (rows as List).whereType<Map>().toList());
      }
    } catch (e) {
      if (mounted && request == generation) setState(() => error = '$e');
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.products ? 'Select products' : 'Select agents'),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: () => Navigator.pop(context, selected.toList()),
          child: Text('Use ${selected.length} selections'),
        ),
      ),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            decoration: const InputDecoration(
              labelText: 'Search',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (q) {
              timer?.cancel();
              timer = Timer(const Duration(milliseconds: 350), () => search(q));
            },
          ),
        ),
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
        Expanded(
          child: ListView(
            children: records.map((r) {
              final name =
                  '${r['name'] ?? '${r['firstname'] ?? ''} ${r['lastname'] ?? ''}'}'
                      .trim();
              return CheckboxListTile(
                title: Text(name),
                value: selected.contains(name),
                onChanged: (checked) => setState(() {
                  checked == true ? selected.add(name) : selected.remove(name);
                }),
              );
            }).toList(),
          ),
        ),
      ],
    ),
  );
}
