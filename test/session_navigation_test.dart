import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/main.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/providers/product_provider.dart';
import 'package:metis_mobile/providers/cart_provider.dart';
import 'package:metis_mobile/providers/workspace_navigation.dart';

class NavigationAuth extends AuthProvider {
  bool active = true;
  @override
  bool get isAuthenticated => active;
  @override
  bool get isInitializing => false;
  @override
  Map<String, dynamic>? get user =>
      active ? {'id': 1, 'name': 'Test user'} : null;
  void expire() {
    active = false;
    notifyListeners();
  }
}

void main() {
  testWidgets('expired session removes a pushed protected screen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final auth = NavigationAuth();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
    final mainContext = tester.element(find.byType(MainScreen));
    final navigation = mainContext.read<WorkspaceNavigation>();
    navigation.select(1);
    await tester.pumpAndSettle();
    expect(find.text('Product Catalog'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dashboard'));
    await tester.pumpAndSettle();
    expect(navigation.index, 0);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Protected detail')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Protected detail'), findsOneWidget);
    auth.expire();
    await tester.pumpAndSettle();
    expect(find.text('Protected detail'), findsNothing);
    expect(find.text('Sign In'), findsOneWidget);
  });
}
