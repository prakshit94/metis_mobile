import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'order_display.dart';

class CheckoutSelectionDialog extends StatefulWidget {
  const CheckoutSelectionDialog({
    super.key,
    required this.warehouses,
    required this.addresses,
    this.warehouse,
    this.shipping,
    this.billing,
    required this.sameAddress,
  });
  final List<Map<String, dynamic>> warehouses, addresses;
  final String? warehouse, shipping, billing;
  final bool sameAddress;
  @override
  State<CheckoutSelectionDialog> createState() =>
      _CheckoutSelectionDialogState();
}

class _CheckoutSelectionDialogState extends State<CheckoutSelectionDialog> {
  final form = GlobalKey<FormState>();
  late String? warehouse = widget.warehouse,
      shipping = widget.shipping,
      billing = widget.billing;
  late bool sameAddress = widget.sameAddress;
  Widget select(
    String label,
    String? value,
    List<Map<String, dynamic>> rows,
    ValueChanged<String?> changed, {
    bool address = false,
  }) {
    final selected = rows.where((row) => '${row['id']}' == value).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey('$label-$value'),
            initialValue: selected == null ? null : value,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: rows
                .map(
                  (row) => DropdownMenuItem(
                    value: '${row['id']}',
                    child: Text(
                      '${row['name'] ?? row['label'] ?? row['id']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            validator: (v) => v == null ? 'Select $label to continue' : null,
            onChanged: changed,
          ),
          if (address && selected != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                fullOrderAddress(selected),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    title: const Text('Complete delivery details'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Choose your warehouse and addresses before reviewing this order.',
                ),
              ),
              select(
                'Warehouse',
                warehouse,
                widget.warehouses,
                (v) => setState(() => warehouse = v),
              ),
              if (widget.warehouses.isEmpty)
                const Text(
                  'No warehouse is available for this account. Contact your administrator.',
                ),
              select(
                'Shipping address',
                shipping,
                widget.addresses,
                (v) => setState(() => shipping = v),
                address: true,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bill to shipping address'),
                value: sameAddress,
                onChanged: (v) => setState(() => sameAddress = v),
              ),
              if (!sameAddress)
                select(
                  'Billing address',
                  billing,
                  widget.addresses,
                  (v) => setState(() => billing = v),
                  address: true,
                ),
              if (widget.addresses.isEmpty) ...[
                const Text('Add a customer address to continue.'),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, <String, dynamic>{
                    'add_address': true,
                  }),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Add address'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: widget.warehouses.isEmpty || widget.addresses.isEmpty
            ? null
            : () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, <String, dynamic>{
                    'warehouse': warehouse,
                    'shipping': shipping,
                    'billing': sameAddress ? shipping : billing,
                    'same_address': sameAddress,
                  });
                }
              },
        child: const Text('Continue to review'),
      ),
    ],
  );
}
