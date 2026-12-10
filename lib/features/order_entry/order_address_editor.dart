import 'order_display.dart';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';

class OrderAddressEditor extends StatefulWidget {
  const OrderAddressEditor({
    super.key,
    required this.api,
    required this.customerId,
    this.address,
  });
  final ApiService api;
  final int customerId;
  final Map<String, dynamic>? address;
  @override
  State<OrderAddressEditor> createState() => _OrderAddressEditorState();
}

class _OrderAddressEditorState extends State<OrderAddressEditor> {
  late final label = TextEditingController(
    text: '${widget.address?['label'] ?? 'Home'}',
  );
  late final line1 = TextEditingController(
    text: '${widget.address?['address_line_1'] ?? ''}',
  );
  late final line2 = TextEditingController(
    text: '${widget.address?['address_line_2'] ?? ''}',
  );
  late dynamic villageId =
      widget.address?['village_id'] ?? widget.address?['village']?['id'];
  late String villageName = villageDetails(
    widget.address?['village'] is Map
        ? widget.address!['village'] as Map
        : widget.address ?? {},
  );
  List<Map> villages = [];
  bool busy = false;
  String? error;
  int generation = 0;
  @override
  void dispose() {
    label.dispose();
    line1.dispose();
    line2.dispose();
    super.dispose();
  }

  Future<void> search(String query) async {
    final request = ++generation;
    if (query.trim().length < 2) {
      setState(() => villages = []);
      return;
    }
    try {
      final data = await widget.api.orderWorkspaceRequest(
        '/villages/search',
        query: {'q': query},
      );
      if (mounted && request == generation) {
        setState(
          () => villages = (data['data'] as List).whereType<Map>().toList(),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> save() async {
    if (label.text.trim().isEmpty || villageId == null) {
      setState(
        () =>
            error = 'Enter an address label and select a village from search.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final id = widget.address?['id'];
      await widget.api.orderWorkspaceRequest(
        '/customers/${widget.customerId}/addresses${id == null ? '' : '/$id'}',
        method: id == null ? 'POST' : 'PUT',
        data: {
          'label': label.text.trim(),
          'address_line_1': line1.text.trim(),
          'address_line_2': line2.text.trim(),
          'village_id': villageId,
          'status': 'active',
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.address == null ? 'Add address' : 'Edit address'),
    ),
    body: AbsorbPointer(
      absorbing: busy,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          TextField(
            controller: label,
            decoration: const InputDecoration(labelText: 'Label'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: line1,
            decoration: const InputDecoration(labelText: 'Address line 1'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: line2,
            decoration: const InputDecoration(labelText: 'Address line 2'),
          ),
          const SizedBox(height: 16),
          Text(
            'Selected village: ${villageName.isEmpty ? 'Select below' : villageName}',
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Search village or pincode',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: search,
          ),
          ...villages.map(
            (v) => ListTile(
              title: Text('${v['village_name'] ?? v['name']}'),
              subtitle: Text(villageDetails(v)),
              trailing: '$villageId' == '${v['id']}'
                  ? const Icon(Icons.check_circle_outline)
                  : null,
              onTap: () => setState(() {
                villageId = v['id'];
                villageName = villageDetails(v);
                villages = [];
              }),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Saving…' : 'Save address'),
          ),
        ],
      ),
    ),
  );
}
