import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:metis_mobile/main.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/providers/product_provider.dart';
import 'package:metis_mobile/providers/cart_provider.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider();
    await auth.restoreSession();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => auth),
          ChangeNotifierProvider(create: (_) => ProductProvider()),
          ChangeNotifierProvider(create: (_) => CartProvider()),
        ],
        child: const MyApp(),
      ),
    );

    // Verify that the login screen or main screen appears.
    expect(find.text('Sign In'), findsOneWidget);
  });
}
