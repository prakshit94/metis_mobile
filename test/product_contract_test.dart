import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/models/product.dart';

void main() {
  test('missing stock does not fabricate inventory', () {
    expect(Product.fromJson({'id': 1, 'name': 'Product'}).currentStock, 0);
    expect(Product.fromJson({'id': 1, 'stock': 12}).currentStock, 12);
  });
  test(
    'image storage paths remain intact and use configured backend origin',
    () {
      final base = Uri.parse('https://metis.example/api');
      expect(
        Product.fromJson({
          'image': '/storage/products/item.png',
        }, apiBase: base).imageUrl,
        'https://metis.example/storage/products/item.png',
      );
      expect(
        Product.fromJson({
          'image': 'http://localhost/storage/products/item.png',
        }, apiBase: base).imageUrl,
        'https://metis.example/storage/products/item.png',
      );
      expect(
        Product.fromJson({
          'image': 'https://cdn.example/item.png',
        }, apiBase: base).imageUrl,
        'https://cdn.example/item.png',
      );
    },
  );
}
