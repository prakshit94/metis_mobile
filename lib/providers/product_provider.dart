import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../models/product.dart';

class ProductProvider with ChangeNotifier {
  ProductProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();
  final ApiService _apiService;
  bool _authenticated = false;
  int _generation = 0;
  void setAuthenticated(bool value) {
    if (_authenticated == value) return;
    _authenticated = value;
    _generation++;
    if (value) {
      Future.microtask(fetchProducts);
    } else {
      _products = [];
      _error = null;
      _isLoading = false;
    }
  }

  List<Product> _products = [];
  bool _isLoading = false;
  String? _error;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> fetchProducts() async {
    final generation = _generation;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _apiService.getSalesCatalog();
      if (generation != _generation) return;
      _products = data
          .map(
            (json) => Product.fromJson(
              json as Map<String, dynamic>,
              apiBase: Uri.parse(ApiService.effectiveBaseUrl),
            ),
          )
          .toList();
    } catch (e) {
      if (generation != _generation) return;
      _products = [];
      _error = 'Could not load products. Check your connection and retry.';
    }
    _isLoading = false;
    notifyListeners();
  }
}
