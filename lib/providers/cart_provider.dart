import 'package:flutter/material.dart';

import '../models/product.dart';

class CartItem {
  final Product product;
  int quantity;

  CartItem({required this.product, this.quantity = 1});

  double get unitPrice => product.sellingPrice;

  double get unitDiscount {
    if (product.defaultDiscount <= 0) return 0;
    if (product.defaultDiscountType == 'percent') {
      return ((unitPrice * product.defaultDiscount) / 100.0)
          .clamp(0.0, unitPrice)
          .toDouble();
    }
    return product.defaultDiscount.clamp(0.0, unitPrice).toDouble();
  }

  double get unitTax {
    final discountedPrice = unitPrice - unitDiscount;
    return (discountedPrice * product.taxRate) / 100.0;
  }

  double get subtotal => unitPrice * quantity;
  double get totalDiscount => unitDiscount * quantity;
  double get totalTax => unitTax * quantity;
  double get total => (unitPrice - unitDiscount + unitTax) * quantity;
}

class CartProvider with ChangeNotifier {
  String? _session;
  void setSession(String? session) {
    if (_session == session) return;
    _session = session;
    _items.clear();
    _selectedCustomer = null;
  }

  final Map<String, CartItem> _items = {};
  Map<String, dynamic>? _selectedCustomer;

  Map<String, CartItem> get items => _items;
  Map<String, dynamic>? get selectedCustomer => _selectedCustomer;

  void setCustomer(Map<String, dynamic>? customer) {
    _selectedCustomer = customer;
    notifyListeners();
  }

  int get itemCount => _items.length;
  int get totalQuantity =>
      _items.values.fold(0, (total, item) => total + item.quantity);

  double get subtotal =>
      _items.values.fold(0.0, (sum, item) => sum + item.subtotal);
  double get totalDiscount =>
      _items.values.fold(0.0, (sum, item) => sum + item.totalDiscount);
  double get totalTax =>
      _items.values.fold(0.0, (sum, item) => sum + item.totalTax);
  double get totalAmount =>
      _items.values.fold(0.0, (sum, item) => sum + item.total);

  void addItem(Product product) =>
      setQuantity(product, getQuantity(product.id) + 1);

  void removeItem(String productId) {
    _items.remove(productId);
    notifyListeners();
  }

  void removeSingleItem(String productId) {
    if (!_items.containsKey(productId)) return;
    if (_items[productId]!.quantity > 1) {
      _items.update(
        productId,
        (existing) => CartItem(
          product: existing.product,
          quantity: existing.quantity - 1,
        ),
      );
    } else {
      _items.remove(productId);
    }
    notifyListeners();
  }

  void setQuantity(Product product, int qty) {
    final next = qty.clamp(0, product.maxSelectableQuantity);
    if (next == 0) {
      _items.remove(product.id);
    } else {
      _items[product.id] = CartItem(product: product, quantity: next);
    }
    notifyListeners();
  }

  int getQuantity(String productId) {
    return _items[productId]?.quantity ?? 0;
  }

  void clear() {
    _items.clear();
    _selectedCustomer = null;
    notifyListeners();
  }
}
