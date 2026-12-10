import 'dart:math' as math;

/// Eligibility and quantity rules used by the web Create Order workspace.
/// The API's available_stock remains authoritative for catalogue filtering.
class SalesProductPolicy {
  const SalesProductPolicy(
    this.product, {
    this.warehouseId,
    this.originalOrder,
  });
  final Map<String, dynamic> product;
  final String? warehouseId;
  final Map<String, dynamic>? originalOrder;
  static double number(dynamic value) => double.tryParse('$value') ?? 0;
  static bool flag(dynamic value) =>
      value == true ||
      value == 1 ||
      '$value'.toLowerCase() == 'true' ||
      value == '1';
  List<Map> get stocks => product['warehouse_stocks'] is List
      ? (product['warehouse_stocks'] as List).whereType<Map>().toList()
      : [];
  Map? get selectedStock => warehouseId == null
      ? null
      : stocks
            .where((row) => '${row['warehouse_id']}' == warehouseId)
            .firstOrNull;
  bool get skuEnabled {
    if (!flag(product['is_sku_enabled'])) return false;
    final override = selectedStock?['is_sku_enabled'];
    return override == null || flag(override);
  }

  double get serverAvailable => math.max(0, number(product['available_stock']));
  bool matchesStockFilter(String filter) {
    if (!skuEnabled) return false;
    return switch (filter) {
      'available' || 'in-stock' => serverAvailable > 0,
      'out-of-stock' || 'out_of_stock' => serverAvailable <= 0,
      'low-stock' || 'low_stock' =>
        physicalAvailable > 0 &&
            physicalAvailable <= number(product['min_stock_level']),
      _ => true,
    };
  }

  double get originalQuantity {
    final order = originalOrder;
    if (order == null ||
        warehouseId == null ||
        '${order['warehouse_id']}' != warehouseId) {
      return 0;
    }
    if (![
          'future_order',
          'pending',
          'pending_confirmation',
        ].contains(order['status']) &&
        !(order['status'] == 'confirmed' && order['type'] == 'sale')) {
      return 0;
    }
    if (order['items'] is! List) return 0;
    return (order['items'] as List)
        .whereType<Map>()
        .where(
          (item) =>
              '${item['product_id']}' == '${product['id']}' &&
              !flag(item['is_gift']),
        )
        .fold<double>(0, (total, item) => total + number(item['quantity']));
  }

  double get physicalAvailable {
    if (warehouseId != null && stocks.isNotEmpty) {
      return number(selectedStock?['available']);
    }
    return number(product['stock_qty'] ?? product['stock']) -
        number(product['reserved_qty']) -
        number(product['pending_qty']);
  }

  bool get allowOverselling =>
      flag(selectedStock?['allow_overselling'] ?? product['allow_overselling']);
  double get oversellingLimit {
    final override = selectedStock?['overselling_qty'];
    if (override != null) return math.max(0, number(override));
    final base = number(product['overselling_qty']);
    // This is the web's configured fallback only when overselling is enabled.
    return base > 0 ? base : 999;
  }

  double get maxQuantity => !skuEnabled
      ? 0
      : math.max(
          0,
          physicalAvailable +
              originalQuantity +
              (allowOverselling ? oversellingLimit : 0),
        );
  bool canAdd(int quantity) => skuEnabled && quantity < maxQuantity.floor();
  double remainingStock(int quantity) =>
      math.max(0, physicalAvailable + originalQuantity - quantity);
  double remainingOversell(int quantity) => !allowOverselling
      ? 0
      : math.max(
          0,
          oversellingLimit -
              math.max(0, quantity - physicalAvailable - originalQuantity),
        );
}
