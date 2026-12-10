import 'package:flutter/material.dart';

import '../../services/api_service.dart';

class ShippingDetailsDialog extends StatefulWidget {
  const ShippingDetailsDialog({super.key, required this.api});
  final ApiService api;
  @override
  State<ShippingDetailsDialog> createState() => _ShippingDetailsDialogState();
}

class _ShippingDetailsDialogState extends State<ShippingDetailsDialog> {
  final form = GlobalKey<FormState>();
  final carrier = TextEditingController();
  final tracking = TextEditingController();
  List<Map<String, dynamic>> services = [];
  String? selected;
  String? provider;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    carrier.dispose();
    tracking.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final rows = await widget.api.getShippingServices();
      if (mounted) setState(() => services = rows);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Carrier options could not be loaded. Retry or enter the carrier name.',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = services.where((s) => '${s['id']}' == selected).firstOrNull;
    final providers = (service?['providers'] as List? ?? [])
        .whereType<Map>()
        .where((p) => p['is_active'] != false && p['is_active'] != 0)
        .toList();
    return AlertDialog(
      title: const Text('Shipping details'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Choose the carrier and provide tracking details before marking this order ready to ship.',
                ),
                const SizedBox(height: 20),
                if (loading) const LinearProgressIndicator(),
                if (error != null) ...[
                  Text(error!),
                  TextButton(
                    onPressed: load,
                    child: const Text('Retry carriers'),
                  ),
                ],
                if (services.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: selected,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Carrier'),
                    items: services
                        .map(
                          (s) => DropdownMenuItem(
                            value: '${s['id']}',
                            child: Text(
                              '${s['name']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: loading
                        ? null
                        : (v) => setState(() {
                            selected = v;
                            provider = null;
                          }),
                    validator: (v) => v == null ? 'Select a carrier' : null,
                  )
                else
                  TextFormField(
                    controller: carrier,
                    enabled: !loading,
                    maxLength: 255,
                    decoration: const InputDecoration(
                      labelText: 'Carrier name',
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter a carrier name'
                        : null,
                  ),
                if (providers.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey(selected),
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Service provider (optional)',
                    ),
                    items: providers
                        .map(
                          (p) => DropdownMenuItem(
                            value: '${p['id']}',
                            child: Text(
                              '${p['name']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => provider = v,
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: tracking,
                  maxLength: 255,
                  decoration: const InputDecoration(
                    labelText: 'Tracking number (optional)',
                    helperText: 'Carrier-specific tracking rules are validated by the server.',
                    helperMaxLines: 3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: loading
              ? null
              : () {
                  if (!form.currentState!.validate()) return;
                  Navigator.pop(context, <String, dynamic>{
                    'carrier_name': service?['name'] ?? carrier.text.trim(),
                    if (provider != null)
                      'service_provider_id': int.parse(provider!),
                    if (tracking.text.trim().isNotEmpty)
                      'tracking_no': tracking.text.trim(),
                  });
                },
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
