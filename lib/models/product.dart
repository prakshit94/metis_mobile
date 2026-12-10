import 'dart:math' as math;

class CategoryInfo {
  final String id;
  final String name;

  CategoryInfo({required this.id, required this.name});

  factory CategoryInfo.fromJson(Map<String, dynamic> json) {
    return CategoryInfo(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
    );
  }
}

class BrandInfo {
  final String id;
  final String name;

  BrandInfo({required this.id, required this.name});

  factory BrandInfo.fromJson(Map<String, dynamic> json) {
    return BrandInfo(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
    );
  }
}

class Product {
  final String id;
  final String name;
  final String description;
  final double price;
  final String imageUrl;
  final String sku;
  final String? grade;
  final double mrp;
  final double sellingPrice;
  final double defaultDiscount;
  final String defaultDiscountType;
  final double weightG;
  final bool allowOverselling;
  final int oversellingQty;
  final bool manageStock;
  final bool isSkuEnabled;
  final double taxRate;
  final double currentStock;
  final Map<String, dynamic> salesData;
  int get maxSelectableQuantity {
    if (!isSkuEnabled || salesData['status'] == 'draft') return 0;
    final capacity = double.tryParse('${salesData['available_stock']}');
    return math.max(
      0,
      (capacity ??
              (currentStock +
                  (allowOverselling
                      ? (oversellingQty > 0 ? oversellingQty : 999)
                      : 0)))
          .floor(),
    );
  }

  final CategoryInfo? category;
  final BrandInfo? brand;

  Product({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.sku,
    this.grade,
    required this.mrp,
    required this.sellingPrice,
    required this.defaultDiscount,
    required this.defaultDiscountType,
    required this.weightG,
    required this.allowOverselling,
    required this.oversellingQty,
    required this.manageStock,
    required this.isSkuEnabled,
    required this.taxRate,
    required this.currentStock,
    this.salesData = const {},
    this.category,
    this.brand,
  });

  factory Product.fromJson(Map<String, dynamic> json, {Uri? apiBase}) {
    // Basic fields
    final sellingPrice =
        double.tryParse(json['selling_price']?.toString() ?? '0') ?? 0.0;

    // Attempt to extract stock from warehouse_stocks array if it exists
    double stock = 0.0;
    if (json['warehouse_stocks'] != null && json['warehouse_stocks'] is List) {
      for (var inv in json['warehouse_stocks']) {
        stock += double.tryParse(inv['available']?.toString() ?? '0') ?? 0.0;
      }
    } else {
      stock =
          double.tryParse(
            (json['stock'] ?? json['current_stock'])?.toString() ?? '0',
          ) ??
          0.0;
    }

    String rawImageUrl = (json['image_url'] ?? json['image'] ?? '').toString();
    final image = Uri.tryParse(rawImageUrl);
    if (apiBase != null && image != null && rawImageUrl.isNotEmpty) {
      final origin = Uri(
        scheme: apiBase.scheme,
        host: apiBase.host,
        port: apiBase.hasPort ? apiBase.port : null,
      );
      if (!image.hasScheme || ['localhost', '127.0.0.1'].contains(image.host)) {
        rawImageUrl = origin
            .resolve(
              image.hasScheme
                  ? image.path + (image.hasQuery ? '?${image.query}' : '')
                  : rawImageUrl,
            )
            .toString();
      }
    }

    return Product(
      salesData: Map<String, dynamic>.unmodifiable(json),
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      price: sellingPrice,
      imageUrl: rawImageUrl,
      sku: json['sku'] ?? '',
      grade: json['grade'],
      mrp: double.tryParse(json['mrp']?.toString() ?? '0') ?? 0.0,
      sellingPrice: sellingPrice,
      defaultDiscount:
          double.tryParse(json['default_discount']?.toString() ?? '0') ?? 0.0,
      defaultDiscountType: json['default_discount_type'] ?? 'percent',
      weightG: double.tryParse(json['weight_g']?.toString() ?? '0') ?? 0.0,
      allowOverselling:
          json['allow_overselling'] == true || json['allow_overselling'] == 1,
      oversellingQty:
          int.tryParse(json['overselling_qty']?.toString() ?? '0') ?? 0,
      manageStock: json['manage_stock'] == true || json['manage_stock'] == 1,
      isSkuEnabled:
          json['is_sku_enabled'] == true || json['is_sku_enabled'] == 1,
      taxRate: double.tryParse(json['tax_rate']?.toString() ?? '0') ?? 0.0, // Assuming tax_rate might be directly available or from relationship
      currentStock: stock,
      category:
          json['category_data'] != null &&
              json['category_data'] is Map<String, dynamic>
          ? CategoryInfo.fromJson(json['category_data'])
          : json['category'] is Map
          ? CategoryInfo.fromJson(Map<String, dynamic>.from(json['category']))
          : json['category'] is String && '${json['category']}'.isNotEmpty
          ? CategoryInfo(
              id: '${json['category_id'] ?? ''}',
              name: '${json['category']}',
            )
          : null,
      brand:
          json['brand_data'] != null &&
              json['brand_data'] is Map<String, dynamic>
          ? BrandInfo.fromJson(json['brand_data'])
          : json['brand'] is Map
          ? BrandInfo.fromJson(Map<String, dynamic>.from(json['brand']))
          : json['brand'] is String && '${json['brand']}'.isNotEmpty
          ? BrandInfo(id: '${json['brand_id'] ?? ''}', name: '${json['brand']}')
          : null,
    );
  }
}
