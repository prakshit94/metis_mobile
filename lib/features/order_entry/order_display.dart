import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../services/api_service.dart';

String _text(dynamic value) =>
    value == null || '$value'.trim() == 'null' ? '' : '$value'.trim();
String _first(List<dynamic> values) =>
    values.map(_text).firstWhere((v) => v.isNotEmpty, orElse: () => '');

/// Same geographic fields and nested-village precedence as the web workspace.
String villageDetails(Map village) => [
  for (final entry in {
    'Village': _first([village['village_name'], village['name']]),
    'PO': _first([village['post_so_name'], village['post_office']]),
    'Taluka': _first([village['taluka_name'], village['taluka']]),
    'District': _first([village['district_name'], village['district']]),
    'State': _first([village['state_name'], village['state']]),
    'Pincode': _first([village['pincode'], village['pin_code']]),
  }.entries)
    if (entry.value.isNotEmpty) '${entry.key}: ${entry.value}',
].join(', ');

String fullOrderAddress(Map address) {
  final village = address['village'] is Map
      ? address['village'] as Map
      : const {};
  final geography = {
    'village_name': _first([
      village['village_name'],
      village['name'],
      address['village_name'],
    ]),
    'post_so_name': _first([village['post_so_name'], address['post_office']]),
    'taluka_name': _first([village['taluka_name'], address['taluka']]),
    'district_name': _first([village['district_name'], address['district']]),
    'state_name': _first([address['state'], village['state_name']]),
    'pincode': _first([address['pincode'], village['pincode']]),
  };
  return [
    _text(address['address_line_1']),
    _text(address['address_line_2']),
    villageDetails(geography),
    if (_text(address['city']).isNotEmpty &&
        _text(address['city']) != geography['district_name'])
      _text(address['city']),
  ].where((line) => line.isNotEmpty).join('\n');
}

class OrderProductImage extends StatelessWidget {
  const OrderProductImage({super.key, required this.product, this.size = 64});
  final Map<String, dynamic> product;
  final double size;
  @override
  Widget build(BuildContext context) {
    final raw = {...product};
    raw['image_url'] = _first([product['image_url'], product['image']]);
    if (_text(raw['image_url']).isEmpty &&
        _text(raw['image']).isEmpty &&
        _text(raw['image_path']).isNotEmpty) {
      raw['image_url'] =
          '/storage/${_text(raw['image_path']).replaceFirst(RegExp(r'^/'), '')}';
    }
    final url = Product.fromJson(
      raw,
      apiBase: Uri.parse(ApiService.effectiveBaseUrl),
    ).imageUrl;
    Widget placeholder() => ColoredBox(
      color: Theme.of(context).colorScheme.primary.withAlpha(12),
      child: Icon(
        Icons.image_outlined,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
    return Semantics(
      label: 'Product image: ${product['name'] ?? ''}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: size,
          height: size,
          child: url.isEmpty
              ? placeholder()
              : Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, error, stack) => placeholder(),
                  loadingBuilder: (_, child, progress) =>
                      progress == null ? child : placeholder(),
                ),
        ),
      ),
    );
  }
}
