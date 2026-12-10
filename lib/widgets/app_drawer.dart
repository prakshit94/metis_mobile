import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../providers/auth_provider.dart';
import '../providers/workspace_navigation.dart';
import '../features/tracking/tracking_screen.dart';
import '../features/enterprise/enterprise_screen.dart';
import '../screens/catalog_screen.dart';
import '../screens/orders_screen.dart';
import '../screens/customers_screen.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  Widget _buildDrawerItem({
    required String iconSrc,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: SvgPicture.asset(
        iconSrc,
        height: 22,
        colorFilter: ColorFilter.mode(
          isDestructive ? Colors.red.shade400 : Colors.grey.shade700,
          BlendMode.srcIn,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isDestructive ? Colors.red.shade600 : Colors.grey.shade800,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 24.0,
        vertical: 4.0,
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;
    final String fullName =
        [
          user?['first_name'],
          user?['last_name'],
        ].where((e) => e != null && e.isNotEmpty).join(' ').trim().isEmpty
        ? (user?['name'] ?? 'Guest User')
        : [
            user?['first_name'],
            user?['last_name'],
          ].where((e) => e != null).join(' ');
    final String email = user?['email'] ?? 'No email provided';
    final theme = Theme.of(context);

    return Drawer(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Custom Premium Header
          Container(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 24,
              bottom: 24,
              left: 24,
              right: 24,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withAlpha(15),
              borderRadius: const BorderRadius.only(
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.primary.withAlpha(30),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: theme.colorScheme.primary.withAlpha(50),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    BootstrapIcons.person_fill,
                    color: theme.colorScheme.primary,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  fullName,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.grey.shade600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Scrollable Menu Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              children: [
                _buildDrawerItem(
                  iconSrc: "assets/icons/Shop.svg",
                  title: 'Dashboard',
                  onTap: () {
                    context.read<WorkspaceNavigation>().select(0);
                    Navigator.pop(context);
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                ),
                _buildDrawerItem(
                  iconSrc: "assets/icons/Product.svg",
                  title: 'Product Catalog',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CatalogScreen()),
                    );
                  },
                ),
                _buildDrawerItem(
                  iconSrc: "assets/icons/Order.svg",
                  title: 'Manage Orders',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const OrdersScreen()),
                    );
                  },
                ),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 12.0,
                  ),
                  child: Divider(color: Colors.grey.shade200, height: 1),
                ),

                Padding(
                  padding: const EdgeInsets.only(
                    left: 24.0,
                    bottom: 8.0,
                    top: 4.0,
                  ),
                  child: Text(
                    'ENTERPRISE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade500,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),

                _buildDrawerItem(
                  iconSrc: "assets/icons/Profile.svg",
                  title: 'Customers',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CustomersScreen(),
                      ),
                    );
                  },
                ),
                if (auth.can('trips-use') ||
                    auth.can('trips-review-direct-reports'))
                  _buildDrawerItem(
                    iconSrc: 'assets/icons/Mylocation.svg',
                    title: 'Field Operations',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TrackingScreen(),
                        ),
                      );
                    },
                  ),
                if (auth.can('stockmanagement-view') &&
                    auth.can('product-view'))
                  _buildDrawerItem(
                    iconSrc: 'assets/icons/Delivery.svg',
                    title: 'Inventory',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const EnterpriseScreen(
                            module: EnterpriseModule.inventory,
                          ),
                        ),
                      );
                    },
                  ),
                if (auth.can('analytics-view'))
                  _buildDrawerItem(
                    iconSrc: 'assets/icons/Category.svg',
                    title: 'Analytics',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const EnterpriseScreen(
                            module: EnterpriseModule.analytics,
                          ),
                        ),
                      );
                    },
                  ),
                if (auth.can('purchaseorder-view'))
                  _buildDrawerItem(
                    iconSrc: 'assets/icons/Bag.svg',
                    title: 'Procurement',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const EnterpriseScreen(
                            module: EnterpriseModule.procurement,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),

          // Premium Footer
          Container(
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      await auth.logout();
                      navigator.popUntil((route) => route.isFirst);
                    },
                    icon: const Icon(
                      BootstrapIcons.box_arrow_right,
                      color: Colors.red,
                    ),
                    label: const Text(
                      'Sign Out',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      side: BorderSide(color: Colors.red.shade200),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Metis Mobile App v1.0.0',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade400,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
