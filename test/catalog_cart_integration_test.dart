import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/models/product.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/providers/cart_provider.dart';
import 'package:metis_mobile/providers/product_provider.dart';
import 'package:metis_mobile/providers/workspace_navigation.dart';
import 'package:metis_mobile/screens/catalog_screen.dart';
import 'package:metis_mobile/screens/cart_screen.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/theme/app_theme.dart';

import 'order_entry_test.dart' show OrderFixtureApi;

Map<String, dynamic> catalogProduct(
  int id, {
  int capacity = 5,
  bool enabled = true,
}) => {
  'id': id,
  'name': 'Catalog product $id',
  'sku': 'SKU-$id',
  'selling_price': 100,
  'is_sku_enabled': enabled,
  'available_stock': capacity,
  'stock_qty': capacity,
  'stock': capacity,
  'category': 'Crop nutrition',
  'category_id': 2,
  'brand': 'Metis',
  'allow_overselling': false,
};

class CatalogCartApi extends OrderFixtureApi {
  @override
  Future<List<dynamic>> getSalesCatalog() async => [
    catalogProduct(7),
    catalogProduct(8, enabled: false),
    catalogProduct(9, capacity: 0),
  ];
  @override
  Future<List<Map<String, dynamic>>> getWarehouses() async => [
    {'id': 2, 'name': 'Main warehouse'},
  ];
  @override
  Future<Map<String, dynamic>?> getCustomer(int id) async =>
      Map<String, dynamic>.from(
        (await getOrderCreateOptions(id))['initialCustomer'],
      );
}

class CatalogAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool forbidSales = false;
  @override
  Future<ResponseBody> fetch(
    RequestOptions request,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(request);
    if (forbidSales && request.path == '/products-search-api') {
      return ResponseBody.fromString(
        '{}',
        403,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    final page = request.queryParameters['page'] as int;
    return ResponseBody.fromString(
      jsonEncode({
        'data': [catalogProduct(page)],
        'last_page': 2,
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('catalog uses paginated sales eligibility and excludes future reservations like Create Order', () async {
    final adapter = CatalogAdapter();
    final api = ApiService(client: Dio()..httpClientAdapter = adapter);
    final products = await api.getSalesCatalog();
    expect(products, hasLength(2));
    expect(
      adapter.requests.map((r) => r.path),
      everyElement('/products-search-api'),
    );
    expect(
      adapter.requests.map((r) => r.queryParameters['exclude_future_orders']),
      everyElement(1),
    );
  });
  test('product-only viewers retain catalog read access without changing permissions', () async {
    final adapter = CatalogAdapter()..forbidSales = true;
    final products = await ApiService(
      client: Dio()..httpClientAdapter = adapter,
    ).getSalesCatalog();
    expect(products, hasLength(2));
    expect(adapter.requests.first.path, '/products-search-api');
    expect(adapter.requests.last.path, '/products');
  });
  test('cart honors backend capacity, warehouse overselling and disabled SKU flags', () {
    final cart = CartProvider();
    final product = Product.fromJson(catalogProduct(7, capacity: 2));
    cart.setQuantity(product, 99);
    expect(cart.getQuantity('7'), 2);
    cart.addItem(product);
    expect(cart.getQuantity('7'), 2);
    final disabled = Product.fromJson(catalogProduct(7, enabled: false));
    cart.addItem(disabled);
    expect(cart.items, isEmpty);
    final oversell = Product.fromJson({
      ...catalogProduct(10, capacity: 3),
      'stock': 0,
      'stock_qty': 0,
    });
    cart.setQuantity(oversell, 3);
    expect(cart.getQuantity('10'), 3);
    expect(oversell.category!.name, 'Crop nutrition');
    expect(oversell.brand!.name, 'Metis');
  });

  Future<void> open(
    WidgetTester tester,
    Widget screen,
    CatalogCartApi api,
    CartProvider cart,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final products = ProductProvider(apiService: api);
    await products.fetchProducts();
    final auth = AuthProvider();
    final navigation = WorkspaceNavigation();
    addTearDown(products.dispose);
    addTearDown(auth.dispose);
    addTearDown(navigation.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: products),
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: navigation),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'catalog defaults to available, hides disabled SKUs and supports out-of-stock selection',
    (tester) async {
      final api = CatalogCartApi();
      final cart = CartProvider();
      addTearDown(cart.dispose);
      await open(tester, CatalogScreen(apiService: api), api, cart);
      expect(find.text('Catalog product 7'), findsOneWidget);
      expect(find.text('Catalog product 8'), findsNothing);
      expect(find.text('Catalog product 9'), findsNothing);
      expect(find.text('All Stock'), findsNothing);
      final categories = tester.widget<DropdownButton<String>>(
        find.byWidgetPredicate(
          (w) => w is DropdownButton<String> && w.value == '',
        ),
      );
      expect(categories.items!.any((item) => item.value == '2'), isTrue);
      await tester.tap(find.byTooltip('Toggle View'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Toggle View'));
      await tester.pumpAndSettle();
      final stock = find.byWidgetPredicate(
        (w) => w is DropdownButton<String> && w.value == 'available',
      );
      await tester.tap(stock);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Out of Stock').last);
      await tester.pumpAndSettle();
      expect(find.text('Catalog product 9'), findsOneWidget);
      expect(find.text('Catalog product 8'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'cart transfers products and delivery selections into canonical review and clears only after order succeeds',
    (tester) async {
      final api = CatalogCartApi();
      final cart = CartProvider();
      addTearDown(cart.dispose);
      cart.setCustomer(await api.getCustomer(90626));
      cart.setQuantity(Product.fromJson(catalogProduct(7)), 2);
      await open(tester, CartScreen(apiService: api), api, cart);
      final proceed = find.text('Continue to create order');
      await tester.ensureVisible(proceed);
      await tester.pumpAndSettle();
      await tester.tap(proceed);
      await tester.pumpAndSettle();
      expect(find.text('Review order • 2 units'), findsOneWidget);
      expect(cart.getQuantity('7'), 2);
      expect(
        api.searches.any((q) => q['ids'] == '7' && q['warehouse_id'] == '2'),
        isTrue,
      );
      await tester.tap(find.text('Review order • 2 units'));
      await tester.pumpAndSettle();
      expect(find.text('Review your order'), findsOneWidget);
      expect(api.preview!['warehouse_id'], '2');
      expect(api.preview!['shipping_address_id'], '11');
      expect((api.preview!['items'] as List).single['quantity'], 2);
      expect(cart.items, isNotEmpty);
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(api.placements, 1);
      expect(cart.items, isEmpty);
      expect(find.text('Record customer call'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'failed placement keeps the original cart and does not open a customer call',
    (tester) async {
      final api = CatalogCartApi()..failPlacement = true;
      final cart = CartProvider();
      addTearDown(cart.dispose);
      cart.setCustomer(await api.getCustomer(90626));
      cart.setQuantity(Product.fromJson(catalogProduct(7)), 2);
      await open(tester, CartScreen(apiService: api), api, cart);
      await tester.ensureVisible(find.text('Continue to create order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to create order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review order • 2 units'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Place order'));
      await tester.pumpAndSettle();
      expect(cart.getQuantity('7'), 2);
      expect(cart.selectedCustomer!['id'], 90626);
      expect(find.text('Record customer call'), findsNothing);
      expect(api.placements, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'empty root cart opens the Catalog tab instead of popping another screen',
    (tester) async {
      final api = CatalogCartApi();
      final cart = CartProvider();
      addTearDown(cart.dispose);
      await open(tester, CartScreen(isRoot: true, apiService: api), api, cart);
      final navigation = Provider.of<WorkspaceNavigation>(
        tester.element(find.byType(CartScreen)),
        listen: false,
      );
      await tester.tap(find.text('Browse products'));
      await tester.pumpAndSettle();
      expect(navigation.index, 1);
    },
  );
}
