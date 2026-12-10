import '../components/workspace/workspace_body.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';

import '../providers/product_provider.dart';
import '../providers/cart_provider.dart';
import '../models/product.dart';
import '../services/api_service.dart';
import '../widgets/app_drawer.dart';
import 'customers_screen.dart';
import 'cart_screen.dart';
import '../providers/workspace_navigation.dart';

class CatalogScreen extends StatefulWidget {
  final bool isRoot;
  const CatalogScreen({super.key, this.isRoot = false, this.apiService});
  final ApiService? apiService;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final ApiService _apiService = widget.apiService ?? ApiService();
  String _searchQuery = '';
  String _stockFilter = 'available';
  String _categoryFilter = '';
  String _viewMode = 'table';
  bool _showCustomerProfile = false;
  String? _loadedCustomerId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final selectedCustomer = Provider.of<CartProvider>(context)
        .selectedCustomer;
    final customerId = selectedCustomer?['id']?.toString();
    if (customerId == _loadedCustomerId) return;
    _loadedCustomerId = customerId;
    if (customerId == null) {
      _showCustomerProfile = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshSelectedCustomer(customerId);
    });
  }

  Future<void> _refreshSelectedCustomer(String customerId) async {
    final id = int.tryParse(customerId);
    if (id == null) return;
    final details = await _apiService.getCustomer(id);
    if (!mounted || details == null) return;
    final cart = Provider.of<CartProvider>(context, listen: false);
    final selected = cart.selectedCustomer;
    if (selected == null || selected['id']?.toString() != customerId) return;
    final merged = <String, dynamic>{...selected, ...details};
    final addresses = details['addresses'];
    if (addresses is! List || addresses.isEmpty) {
      merged['addresses'] =
          selected['addresses'] ??
          selected['customer_addresses'] ??
          selected['customerAddresses'] ??
          selected['shipping_addresses'] ??
          selected['address'] ??
          const <dynamic>[];
    }
    cart.setCustomer(merged);
  }

  void _showCustomerSelection(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CustomersScreen(returnToPreviousScreen: true),
      ),
    );
  }

  Widget _customerDetail(String label, dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: 150,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8, right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 2),
            Text(
              value.toString(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerProfile(Map<String, dynamic> customer) {
    dynamic firstAddressValue =
        customer['addresses'] ??
        customer['customer_addresses'] ??
        customer['customerAddresses'] ??
        customer['shipping_addresses'] ??
        customer['address'];
    if (firstAddressValue is Map &&
        (firstAddressValue['data'] is List ||
            firstAddressValue['addresses'] is List ||
            firstAddressValue['results'] is List)) {
      firstAddressValue =
          firstAddressValue['data'] ??
          firstAddressValue['addresses'] ??
          firstAddressValue['results'];
    }
    final addresses = firstAddressValue is List
        ? firstAddressValue.whereType<Map>().toList()
        : firstAddressValue is Map
        ? [firstAddressValue]
        : const <Map>[];
    final name =
        [customer['firstname'], customer['middlename'], customer['lastname']]
            .where(
              (value) => value != null && value.toString().trim().isNotEmpty,
            )
            .join(' ');

    return Container(
      constraints: const BoxConstraints(maxHeight: 220),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest
            .withAlpha(90),
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              children: [
                _customerDetail('Customer', name),
                _customerDetail('Customer Code', customer['party_code']),
                _customerDetail('Status', customer['status']),
                _customerDetail('Category', customer['category']),
                _customerDetail('Phone', customer['phone']),
                _customerDetail(
                  'Alternate Mobile',
                  customer['alternatemobile'],
                ),
                _customerDetail('Email', customer['email']),
                _customerDetail('Relative Name', customer['relative_name']),
                _customerDetail('Relative Phone', customer['relative_phone']),
                _customerDetail('Company', customer['company_name']),
                _customerDetail('GST Number', customer['gst_no']),
                _customerDetail('PAN Number', customer['pan_no']),
                _customerDetail('Tax Number', customer['tax_no']),
                _customerDetail('Aadhaar Last 4', customer['aadhaar_last4']),
                _customerDetail('KYC Completed', customer['kyc_completed']),
                _customerDetail('KYC Verified At', customer['kyc_verified_at']),
                _customerDetail('Land Area', customer['land_area']),
                _customerDetail('Land Unit', customer['land_unit']),
                _customerDetail('Crops', customer['crops']),
                _customerDetail('Irrigation', customer['irrigation_type']),
                _customerDetail('Credit Limit', customer['credit_limit']),
                _customerDetail('Credit Days', customer['credit_days']),
                _customerDetail(
                  'Credit Valid Till',
                  customer['credit_valid_till'],
                ),
                _customerDetail('Wallet Balance', customer['wallet_balance']),
                _customerDetail(
                  'Outstanding Balance',
                  customer['outstanding_balance'],
                ),
                _customerDetail('Orders Count', customer['orders_count']),
                _customerDetail('Blacklisted', customer['is_blacklisted']),
                _customerDetail('Created', customer['created_at']),
                _customerDetail(
                  'First Purchase',
                  customer['first_purchase_at'],
                ),
                _customerDetail('Last Purchase', customer['last_purchase_at']),
                _customerDetail('Referral Code', customer['referral_code']),
                _customerDetail('Referred By', customer['referred_by']),
                _customerDetail('Source', customer['source']),
                _customerDetail('Tags', customer['tags']),
                _customerDetail('Internal Notes', customer['internal_notes']),
              ],
            ),
            if (addresses.isEmpty)
              Text(
                'No saved addresses',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              )
            else ...[
              const Divider(height: 12),
              for (var index = 0; index < addresses.length; index++)
                _buildCustomerAddressDetails(
                  Map<String, dynamic>.from(addresses[index]),
                  index,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerAddressDetails(Map<String, dynamic> address, int index) {
    final village = address['village'] is Map
        ? Map<String, dynamic>.from(address['village'] as Map)
        : <String, dynamic>{};
    String value(String key, [String? fallback]) =>
        (address[key] ?? fallback ?? '').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${value('label', 'Address ${index + 1}').toUpperCase()}${address['is_default'] == true || address['is_default'] == 1 ? ' · DEFAULT' : ''}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            [
              value('address_line_1'),
              value('address_line_2'),
              value('village_name', village['village_name'] ?? village['name']),
              value('city', village['district_name'] ?? village['district']),
              value('state', village['state_name'] ?? village['state']),
              value('pincode', village['pincode']),
            ].where((part) => part.isNotEmpty).join(', '),
            style: const TextStyle(fontSize: 12),
          ),
          if (village.isNotEmpty)
            Text(
              'Post Office: ${village['post_so_name'] ?? village['post_office'] ?? '—'} · Taluka: ${village['taluka_name'] ?? village['taluka'] ?? '—'}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final allProducts = productProvider.products;
    final cart = Provider.of<CartProvider>(context);

    // Derived customer info
    final selectedCustomer = cart.selectedCustomer;
    final customerName = selectedCustomer != null
        ? [
            selectedCustomer['firstname'],
            selectedCustomer['lastname'],
          ].where((e) => e != null && e.toString().trim().isNotEmpty).join(' ')
        : null;

    // Use backend category IDs so identically named categories stay distinct.
    String categoryKey(Product product) =>
        product.category?.id.isNotEmpty == true
        ? product.category!.id
        : product.category?.name ?? '';
    final categoryLabels = <String, String>{
      for (final product in allProducts)
        if (product.category?.name.isNotEmpty == true)
          categoryKey(product): product.category!.name,
    };
    final categories = categoryLabels.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final effectiveCategory = categoryLabels.containsKey(_categoryFilter)
        ? _categoryFilter
        : '';
    // Filter products
    List<Product> filteredProducts = allProducts.where((p) {
      final matchesSearch =
          p.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          p.sku.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchesCategory =
          effectiveCategory.isEmpty || categoryKey(p) == effectiveCategory;
      bool matchesStock = true;
      if (_stockFilter == 'available') {
        matchesStock = p.maxSelectableQuantity > 0;
      } else if (_stockFilter == 'out_of_stock') {
        matchesStock = p.maxSelectableQuantity <= 0;
      }
      return p.isSkuEnabled &&
          p.salesData['status'] != 'draft' &&
          matchesSearch &&
          matchesCategory &&
          matchesStock;
    }).toList();

    return Scaffold(
      drawer: widget.isRoot ? const AppDrawer() : null,
      appBar: AppBar(
        leading: widget.isRoot
            ? Builder(
                builder: (context) => IconButton(
                  tooltip: 'Open navigation menu',
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              )
            : IconButton(
                tooltip: 'Back to dashboard',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
              ),
        title: const Text('Product Catalog'),
        actions: [
          IconButton(
            icon: Icon(
              _viewMode == 'grid'
                  ? BootstrapIcons.list_ul
                  : BootstrapIcons.grid,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: () {
              setState(() {
                _viewMode = _viewMode == 'grid' ? 'table' : 'grid';
              });
            },
            tooltip: 'Toggle View',
          ),
        ],
      ),
      body: WorkspaceBody(
        maxWidth: 1440,
        child: Column(
          children: [
            const WorkspaceHeading(
              title: 'Product catalog',
              subtitle: 'Choose products and quantities, then open Cart to continue in Create Order.',
              icon: Icons.inventory_2_outlined,
            ),
            // Filter Section
            Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE6E9F0)),
              ),
              child: Column(
                children: [
                  // Customer Selection
                  InkWell(
                    onTap: () => _showCustomerSelection(context),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE6E9F0)),
                        borderRadius: BorderRadius.circular(14),
                        color: const Color(0xFFF9FAFC),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            BootstrapIcons.person_circle,
                            color: selectedCustomer != null
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  selectedCustomer != null
                                      ? (customerName != null &&
                                                customerName.isNotEmpty
                                            ? customerName
                                            : 'Unknown Customer')
                                      : 'Select Customer',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: selectedCustomer != null
                                        ? Colors.black
                                        : Colors.grey.shade600,
                                  ),
                                ),
                                if (selectedCustomer != null)
                                  Text(
                                    selectedCustomer['phone'] ?? '',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (selectedCustomer != null)
                            IconButton(
                              icon: const Icon(
                                BootstrapIcons.x_circle,
                                color: Colors.grey,
                                size: 18,
                              ),
                              style: const ButtonStyle(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () {
                                cart.setCustomer(null);
                                setState(() => _showCustomerProfile = false);
                              },
                            )
                          else
                            const Icon(
                              BootstrapIcons.chevron_right,
                              color: Colors.grey,
                              size: 14,
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (selectedCustomer != null) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => setState(
                          () => _showCustomerProfile = !_showCustomerProfile,
                        ),
                        icon: Icon(
                          _showCustomerProfile
                              ? BootstrapIcons.chevron_up
                              : BootstrapIcons.person_vcard,
                          size: 16,
                        ),
                        label: Text(
                          _showCustomerProfile
                              ? 'Hide details'
                              : 'View details',
                        ),
                      ),
                    ),
                    if (_showCustomerProfile)
                      _buildCustomerProfile(selectedCustomer),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search SKU, name...',
                      prefixIcon: const Icon(BootstrapIcons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE6E9F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE6E9F0)),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF9FAFC),
                    ),
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: DropdownButton<String>(
                            value: _stockFilter,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: const [
                              DropdownMenuItem(
                                value: 'available',
                                child: Text('Available'),
                              ),
                              DropdownMenuItem(
                                value: 'out_of_stock',
                                child: Text('Out of Stock'),
                              ),
                            ],
                            onChanged: (val) {
                              setState(() {
                                _stockFilter = val ?? 'available';
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: DropdownButton<String>(
                            value: effectiveCategory,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: [
                              const DropdownMenuItem(
                                value: '',
                                child: Text('All Categories'),
                              ),
                              ...categories.map(
                                (c) => DropdownMenuItem(
                                  value: c.key,
                                  child: Text(
                                    c.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              setState(() {
                                _categoryFilter = val ?? '';
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Grid Section
            Expanded(
              child: productProvider.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredProducts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            productProvider.error != null
                                ? BootstrapIcons.wifi_off
                                : BootstrapIcons.box_seam,
                            size: 52,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            productProvider.error ??
                                'No products match these filters',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (productProvider.error != null) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: productProvider.fetchProducts,
                              icon: const Icon(BootstrapIcons.arrow_clockwise),
                              label: const Text('Retry loading products'),
                            ),
                          ],
                        ],
                      ),
                    )
                  : _viewMode == 'grid'
                  ? GridView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: filteredProducts.length,
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 280,
                            mainAxisExtent: 420,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                      itemBuilder: (ctx, i) {
                        final p = filteredProducts[i];
                        final qtyInCart = cart.getQuantity(p.id);
                        final hasStock = p.maxSelectableQuantity > 0;

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: qtyInCart > 0
                                  ? Theme.of(context).colorScheme.primary
                                  : const Color(0xFFE6E9F0),
                              width: 1,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: qtyInCart > 0
                                  ? Theme.of(context).colorScheme.primary
                                        .withAlpha(20)
                                  : Colors.white,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Image and Badges
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(14),
                                      ),
                                      child: SizedBox(
                                        height: 160,
                                        child: Container(
                                          color: Colors.white,
                                          child: Image.network(
                                            p.imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const Icon(
                                                      BootstrapIcons.image,
                                                      size: 50,
                                                      color: Colors.grey,
                                                    ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (p.grade != null &&
                                        ['A', 'B', 'C'].contains(p.grade))
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.grade == 'A'
                                                ? Colors.green.shade100
                                                : (p.grade == 'B'
                                                      ? Colors.orange.shade100
                                                      : Colors.red.shade100),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: p.grade == 'A'
                                                  ? Colors.green
                                                  : (p.grade == 'B'
                                                        ? Colors.orange
                                                        : Colors.red),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                BootstrapIcons.star_fill,
                                                size: 10,
                                                color: Colors.orange,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                p.grade!,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                  color: p.grade == 'A'
                                                      ? Colors.green.shade700
                                                      : (p.grade == 'B'
                                                            ? Colors
                                                                  .orange
                                                                  .shade700
                                                            : Colors
                                                                  .red
                                                                  .shade700),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    if (qtyInCart > 0)
                                      Positioned(
                                        top: 8,
                                        right: 8,
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                            color: Colors.green,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            BootstrapIcons.check,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),

                                // Product Details
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(10.0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),

                                        Row(
                                          children: [
                                            if (p.category != null)
                                              Expanded(
                                                child: Text(
                                                  p.category!.name,
                                                  style: TextStyle(
                                                    color: Colors.grey.shade600,
                                                    fontSize: 10,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            if (p.brand != null)
                                              Expanded(
                                                child: Text(
                                                  p.brand!.name,
                                                  style: TextStyle(
                                                    color:
                                                        Colors.orange.shade700,
                                                    fontSize: 10,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.right,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),

                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade200,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                p.sku,
                                                style: TextStyle(
                                                  fontSize: 9,
                                                  color: Colors.grey.shade800,
                                                ),
                                              ),
                                            ),
                                            if (p.weightG > 0) ...[
                                              const SizedBox(width: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  border: Border.all(
                                                    color: Colors.grey.shade300,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  '${p.weightG}g',
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const Spacer(),

                                        // Pricing
                                        if (p.mrp > p.sellingPrice)
                                          Text(
                                            '₹${p.mrp.toStringAsFixed(2)}',
                                            style: TextStyle(
                                              decoration:
                                                  TextDecoration.lineThrough,
                                              color: Colors.red.shade300,
                                              fontSize: 11,
                                            ),
                                          ),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '₹${p.sellingPrice.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                color: Colors.green.shade700,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            if (p.defaultDiscount > 0)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 6,
                                                  bottom: 2,
                                                ),
                                                child: Text(
                                                  '${p.defaultDiscount}${p.defaultDiscountType == 'percent' ? '%' : ' Rs'} OFF',
                                                  style: TextStyle(
                                                    color:
                                                        Colors.green.shade600,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),

                                        // Stock Info
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: p.currentStock > 10
                                                    ? Colors.green
                                                    : (p.currentStock > 0
                                                          ? Colors.orange
                                                          : Colors.red),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                'Stock: ${p.currentStock}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            if (p.allowOverselling)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.orange.shade100,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color:
                                                        Colors.orange.shade300,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      BootstrapIcons.infinity,
                                                      size: 10,
                                                      color: Colors.orange,
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Text(
                                                      '${p.oversellingQty}',
                                                      style: TextStyle(
                                                        color: Colors
                                                            .orange
                                                            .shade800,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),

                                        // Add to Cart / Qty Controls
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Container(
                                                height: 36,
                                                decoration: BoxDecoration(
                                                  border: Border.all(
                                                    color: Colors.grey.shade300,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  color: Colors.white,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(
                                                        BootstrapIcons.dash,
                                                        size: 16,
                                                      ),
                                                      onPressed: qtyInCart > 0
                                                          ? () => cart
                                                                .removeSingleItem(
                                                                  p.id,
                                                                )
                                                          : null,
                                                      style: const ButtonStyle(
                                                        tapTargetSize:
                                                            MaterialTapTargetSize
                                                                .shrinkWrap,
                                                      ),
                                                      padding: EdgeInsets.zero,
                                                      constraints:
                                                          const BoxConstraints(),
                                                      color: qtyInCart > 0
                                                          ? Colors.red
                                                          : Colors.grey,
                                                    ),
                                                    Text(
                                                      qtyInCart > 0
                                                          ? qtyInCart.toString()
                                                          : 'Add',
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                        color: qtyInCart > 0
                                                            ? Colors.black
                                                            : Colors.grey,
                                                      ),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(
                                                        BootstrapIcons.plus,
                                                        size: 16,
                                                      ),
                                                      onPressed:
                                                          hasStock &&
                                                              qtyInCart <
                                                                  p.maxSelectableQuantity
                                                          ? () =>
                                                                cart.addItem(p)
                                                          : null,
                                                      style: const ButtonStyle(
                                                        tapTargetSize:
                                                            MaterialTapTargetSize
                                                                .shrinkWrap,
                                                      ),
                                                      padding: EdgeInsets.zero,
                                                      constraints:
                                                          const BoxConstraints(),
                                                      color: hasStock
                                                          ? Colors.green
                                                          : Colors.grey,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: filteredProducts.length,
                      itemBuilder: (ctx, i) {
                        final p = filteredProducts[i];
                        final qtyInCart = cart.getQuantity(p.id);
                        final hasStock = p.maxSelectableQuantity > 0;

                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: qtyInCart > 0
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: qtyInCart > 0
                                  ? Theme.of(context).colorScheme.primary
                                        .withAlpha(20)
                                  : Colors.white,
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Image
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        width: 70,
                                        height: 70,
                                        color: Colors.white,
                                        child: Image.network(
                                          p.imageUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (ctx, error, stackTrace) =>
                                                  Container(
                                                    width: 70,
                                                    height: 70,
                                                    color: Colors.grey.shade100,
                                                    child: Icon(
                                                      BootstrapIcons.image,
                                                      color:
                                                          Colors.grey.shade400,
                                                    ),
                                                  ),
                                        ),
                                      ),
                                    ),
                                    if (p.grade != null &&
                                        ['A', 'B', 'C'].contains(p.grade))
                                      Positioned(
                                        top: 4,
                                        left: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.grade == 'A'
                                                ? Colors.green.shade100
                                                : (p.grade == 'B'
                                                      ? Colors.orange.shade100
                                                      : Colors.red.shade100),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            border: Border.all(
                                              color: p.grade == 'A'
                                                  ? Colors.green
                                                  : (p.grade == 'B'
                                                        ? Colors.orange
                                                        : Colors.red),
                                            ),
                                          ),
                                          child: Text(
                                            p.grade!,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 10,
                                              color: p.grade == 'A'
                                                  ? Colors.green.shade700
                                                  : (p.grade == 'B'
                                                        ? Colors.orange.shade700
                                                        : Colors.red.shade700),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 12),

                                // Details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        children: [
                                          if (p.category != null)
                                            Text(
                                              p.category!.name,
                                              style: TextStyle(
                                                color: Colors.grey.shade600,
                                                fontSize: 11,
                                              ),
                                            ),
                                          if (p.category != null &&
                                              p.brand != null)
                                            Text(
                                              ' • ',
                                              style: TextStyle(
                                                color: Colors.grey.shade400,
                                                fontSize: 11,
                                              ),
                                            ),
                                          if (p.brand != null)
                                            Text(
                                              p.brand!.name,
                                              style: TextStyle(
                                                color: Colors.orange.shade700,
                                                fontSize: 11,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.shade200,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'SKU: ${p.sku}',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                          ),
                                          if (p.weightG > 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: Colors.grey.shade300,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                '${p.weightG}g',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.grey.shade600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                // Price & Actions
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (p.mrp > p.sellingPrice)
                                      Text(
                                        '₹${p.mrp.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          decoration:
                                              TextDecoration.lineThrough,
                                          color: Colors.red.shade300,
                                          fontSize: 12,
                                        ),
                                      ),
                                    Text(
                                      '₹${p.sellingPrice.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: Colors.green.shade700,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    if (p.defaultDiscount > 0)
                                      Container(
                                        margin: const EdgeInsets.only(top: 2),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: Colors.green.shade200,
                                          ),
                                        ),
                                        child: Text(
                                          '${p.defaultDiscount}${p.defaultDiscountType == 'percent' ? '%' : ' Rs'} OFF',
                                          style: TextStyle(
                                            color: Colors.green.shade700,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.currentStock > 10
                                                ? Colors.green
                                                : (p.currentStock > 0
                                                      ? Colors.orange
                                                      : Colors.red),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            'Stock: ${p.currentStock}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        if (p.allowOverselling) ...[
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.orange.shade100,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: Colors.orange.shade300,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  BootstrapIcons.infinity,
                                                  size: 10,
                                                  color: Colors.orange,
                                                ),
                                                const SizedBox(width: 2),
                                                Text(
                                                  '${p.oversellingQty}',
                                                  style: TextStyle(
                                                    color:
                                                        Colors.orange.shade800,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Qty Controls
                                    Container(
                                      height: 32,
                                      width: 136,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        color: Colors.white,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          IconButton(
                                            icon: const Icon(
                                              BootstrapIcons.dash,
                                              size: 14,
                                            ),
                                            onPressed: qtyInCart > 0
                                                ? () => cart.removeSingleItem(
                                                    p.id,
                                                  )
                                                : null,
                                            style: const ButtonStyle(
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(
                                              minWidth: 32,
                                              minHeight: 32,
                                            ),
                                            color: qtyInCart > 0
                                                ? Colors.red
                                                : Colors.grey,
                                          ),
                                          Text(
                                            qtyInCart > 0
                                                ? qtyInCart.toString()
                                                : 'Add',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: qtyInCart > 0
                                                  ? Colors.black
                                                  : Colors.grey,
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              BootstrapIcons.plus,
                                              size: 14,
                                            ),
                                            onPressed:
                                                hasStock &&
                                                    qtyInCart <
                                                        p.maxSelectableQuantity
                                                ? () => cart.addItem(p)
                                                : null,
                                            style: const ButtonStyle(
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(
                                              minWidth: 32,
                                              minHeight: 32,
                                            ),
                                            color: hasStock
                                                ? Colors.green
                                                : Colors.grey,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: cart.items.isEmpty
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    if (widget.isRoot) {
                      context.read<WorkspaceNavigation>().select(2);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CartScreen(apiService: _apiService),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(BootstrapIcons.bag, size: 19),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'View cart · ${cart.totalQuantity} ${cart.totalQuantity == 1 ? 'item' : 'items'}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '₹${cart.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 8),
                      const Icon(BootstrapIcons.arrow_right, size: 18),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
