import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart' as import_svg;
import 'package:animations/animations.dart' as import_anim;

import 'theme/app_theme.dart';
import 'features/tracking/tracking_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/cart_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/catalog_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/product_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/workspace_navigation.dart';

final _appNavigator = GlobalKey<NavigatorState>();

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..restoreSession()),
        ChangeNotifierProxyProvider<AuthProvider, ProductProvider>(
          create: (_) => ProductProvider(),
          update: (_, auth, products) =>
              products!..setAuthenticated(auth.isAuthenticated),
        ),
        ChangeNotifierProxyProvider<AuthProvider, CartProvider>(
          create: (_) => CartProvider(),
          update: (_, auth, cart) =>
              cart!..setSession(auth.user?['id']?.toString()),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Metis Mobile',
      navigatorKey: _appNavigator,
      builder: (context, child) => ChangeNotifierProvider(
        create: (_) => WorkspaceNavigation(),
        child: _SessionBoundary(child: child ?? const SizedBox.shrink()),
      ),
      theme: AppTheme.lightTheme.copyWith(
        textTheme: GoogleFonts.interTextTheme(AppTheme.lightTheme.textTheme),
      ),
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          if (auth.isInitializing) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return auth.isAuthenticated
              ? const MainScreen()
              : const LoginScreen();
        },
      ),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int get _currentIndex => context.read<WorkspaceNavigation>().index;

  List<Widget> get _screens => [
    HomeScreen(
      onNavigate: (index) {
        context.read<WorkspaceNavigation>().select(index);
      },
    ),
    const CatalogScreen(isRoot: true),
    const CartScreen(isRoot: true),
    const OrdersScreen(isRoot: true),
    const ProfileScreen(isRoot: true),
  ];

  @override
  Widget build(BuildContext context) {
    context.watch<WorkspaceNavigation>();
    return Scaffold(
      body: Row(
        children: [
          if (MediaQuery.sizeOf(context).width >= 1000) ...[
            NavigationRail(
              selectedIndex: _currentIndex,
              onDestinationSelected: (index) =>
                  context.read<WorkspaceNavigation>().select(index),
              backgroundColor: Colors.white,
              indicatorColor: AppTheme.primary.withAlpha(22),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Center(
                    child: Text(
                      'M',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 22,
                      ),
                    ),
                  ),
                ),
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2),
                  label: Text('Catalog'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.shopping_bag_outlined),
                  selectedIcon: Icon(Icons.shopping_bag),
                  label: Text('Cart'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: Text('Orders'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: Text('Profile'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
          ],
          Expanded(
            child: import_anim.PageTransitionSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation, secondAnimation) {
                return import_anim.FadeThroughTransition(
                  animation: animation,
                  secondaryAnimation: secondAnimation,
                  child: child,
                );
              },
              child: _screens[_currentIndex],
            ),
          ),
        ],
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width >= 1000
          ? null
          : Consumer<CartProvider>(
              builder: (context, cart, child) {
                final muted = Theme.of(context).colorScheme.onSurfaceVariant;
                Widget destinationIcon(String asset, {bool active = false}) =>
                    import_svg.SvgPicture.asset(
                      asset,
                      height: 22,
                      width: 22,
                      colorFilter: ColorFilter.mode(
                        active ? AppTheme.primary : muted,
                        BlendMode.srcIn,
                      ),
                    );

                return DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: AppTheme.border)),
                  ),
                  child: NavigationBar(
                    selectedIndex: _currentIndex,
                    onDestinationSelected: (index) =>
                        context.read<WorkspaceNavigation>().select(index),
                    destinations: [
                      NavigationDestination(
                        icon: destinationIcon("assets/icons/Shop.svg"),
                        selectedIcon: destinationIcon(
                          "assets/icons/Shop.svg",
                          active: true,
                        ),
                        label: "Home",
                      ),
                      NavigationDestination(
                        icon: destinationIcon("assets/icons/Category.svg"),
                        selectedIcon: destinationIcon(
                          "assets/icons/Category.svg",
                          active: true,
                        ),
                        label: "Catalog",
                      ),
                      NavigationDestination(
                        icon: cart.itemCount > 0
                            ? Badge(
                                label: Text('${cart.itemCount}'),
                                child: destinationIcon("assets/icons/Bag.svg"),
                              )
                            : destinationIcon("assets/icons/Bag.svg"),
                        selectedIcon: cart.itemCount > 0
                            ? Badge(
                                label: Text('${cart.itemCount}'),
                                child: destinationIcon(
                                  "assets/icons/Bag.svg",
                                  active: true,
                                ),
                              )
                            : destinationIcon(
                                "assets/icons/Bag.svg",
                                active: true,
                              ),
                        label: "Cart",
                      ),
                      NavigationDestination(
                        icon: destinationIcon("assets/icons/Bookmark.svg"),
                        selectedIcon: destinationIcon(
                          "assets/icons/Bookmark.svg",
                          active: true,
                        ),
                        label: "Orders",
                      ),
                      NavigationDestination(
                        icon: destinationIcon("assets/icons/Profile.svg"),
                        selectedIcon: destinationIcon(
                          "assets/icons/Profile.svg",
                          active: true,
                        ),
                        label: "Profile",
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _SessionBoundary extends StatefulWidget {
  const _SessionBoundary({required this.child});
  final Widget child;
  @override
  State<_SessionBoundary> createState() => _SessionBoundaryState();
}

class _SessionBoundaryState extends State<_SessionBoundary>
    with WidgetsBindingObserver {
  bool resumingTracking = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) recoverTracking();
  }

  Future<void> recoverTracking() async {
    if (!mounted ||
        resumingTracking ||
        !trackingSupported ||
        !context.read<AuthProvider>().isAuthenticated) {
      return;
    }
    resumingTracking = true;
    try {
      await TripTracking.resume();
    } catch (_) {
      /* Durable state is retained; the overview offers recovery. */
    } finally {
      resumingTracking = false;
    }
  }

  bool hadSession = false;
  @override
  Widget build(BuildContext context) {
    final authenticated = context.watch<AuthProvider>().isAuthenticated;
    if (hadSession && !authenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<WorkspaceNavigation>().select(0);
        _appNavigator.currentState?.popUntil((route) => route.isFirst);
      });
    }
    hadSession = authenticated;
    return widget.child;
  }
}
