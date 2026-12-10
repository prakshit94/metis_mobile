import '../components/workspace/workspace_body.dart';

import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:provider/provider.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';

import '../providers/cart_provider.dart';
import '../widgets/app_drawer.dart';

import '../services/api_service.dart';
import 'catalog_screen.dart';
import 'customers_screen.dart';
import '../features/order_entry/order_entry_screen.dart';
import '../providers/workspace_navigation.dart';

class CartScreen extends StatefulWidget {
  final bool isRoot;

  const CartScreen({super.key, this.isRoot = false, this.apiService});
  final ApiService? apiService;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final ApiService _apiService = widget.apiService ?? ApiService();
  int? _selectedAddressId;
  String? _addressCustomerId;
  List<Map<String, dynamic>> _warehouses = [];
  int? _selectedWarehouseId;
  bool _isLoadingWarehouses = true;
  bool _isPlacingOrder = false;
  String? _warehouseError;

  @override
  void initState() {
    super.initState();
    _loadWarehouses();
  }

  Future<void> _loadWarehouses() async {
    if (mounted) {
      setState(() {
        _isLoadingWarehouses = true;
        _warehouseError = null;
      });
    }
    final customerId = int.tryParse(
      context.read<CartProvider>().selectedCustomer?['id']?.toString() ?? '',
    );
    try {
      List<Map<String, dynamic>> warehouses;
      try {
        warehouses = await _apiService.getWarehouses();
      } on DioException catch (error) {
        if (error.response?.statusCode != 403 || customerId == null) rethrow;
        final options = await _apiService.getOrderCreateOptions(customerId);
        warehouses = (options['warehouses'] as List? ?? [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
      }
      if (!mounted) return;
      setState(() {
        _warehouses = warehouses;
        final preferred = warehouses.where((warehouse) {
          final isDefault = warehouse['is_default'];
          return isDefault == true ||
              isDefault == 1 ||
              isDefault?.toString() == '1';
        });
        final Map<String, dynamic>? initial = preferred.isNotEmpty
            ? preferred.first
            : warehouses.isNotEmpty
            ? warehouses.first
            : null;
        _selectedWarehouseId = int.tryParse(initial?['id']?.toString() ?? '');
        _isLoadingWarehouses = false;
        _warehouseError = warehouses.isEmpty
            ? 'No active warehouse is available for your account.'
            : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingWarehouses = false;
        _warehouseError = 'Could not load warehouses. Check your access or connection and retry.';
      });
    }
  }

  List<Map<String, dynamic>> _addressesForCustomer(
    Map<String, dynamic>? customer,
  ) {
    if (customer == null) return [];
    dynamic raw =
        customer['addresses'] ??
        customer['customer_addresses'] ??
        customer['customerAddresses'] ??
        customer['shipping_addresses'] ??
        customer['address'];
    if (raw is Map &&
        (raw['data'] is List ||
            raw['addresses'] is List ||
            raw['results'] is List)) {
      raw = raw['data'] ?? raw['addresses'] ?? raw['results'];
    }
    final values = raw is List
        ? raw
        : raw is Map
        ? [raw]
        : const [];
    return values
        .whereType<Map>()
        .map((address) {
          final normalized = Map<String, dynamic>.from(address);
          normalized['id'] = int.tryParse(normalized['id']?.toString() ?? '');
          normalized['village_id'] ??= normalized['village'] is Map
              ? int.tryParse(normalized['village']['id']?.toString() ?? '')
              : null;
          return normalized;
        })
        .where((address) => address['id'] != null)
        .toList();
  }

  int? _addressId(dynamic address) =>
      int.tryParse(address?['id']?.toString() ?? '');

  int? _initialAddressId(List<dynamic> addresses) {
    if (addresses.isEmpty) return null;
    final preferred = addresses.whereType<Map>().where(
      (address) =>
          address['is_default'] == true ||
          address['is_default'] == 1 ||
          address['is_default']?.toString() == '1',
    );
    final address = preferred.isNotEmpty ? preferred.first : addresses.first;
    return _addressId(address);
  }

  dynamic _addressValue(Map<String, dynamic> address, List<String> keys) {
    final village = address['village'] is Map
        ? Map<String, dynamic>.from(address['village'] as Map)
        : <String, dynamic>{};
    for (final key in keys) {
      var value = address[key] ?? village[key];
      if (value is Map) {
        value =
            value['village_name'] ??
            value['name'] ??
            value['label'] ??
            value['post_so_name'] ??
            value['post_office'] ??
            value['taluka_name'] ??
            value['district_name'] ??
            value['state_name'];
      }
      if (value != null && value.toString().trim().isNotEmpty) return value;
    }
    return null;
  }

  Widget? _addressDetail(
    BuildContext context,
    Map<String, dynamic> address,
    String label,
    List<String> keys,
    double width,
  ) {
    final value = _addressValue(address, keys);
    if (value == null) return null;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 10,
              height: 1.15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value.toString().trim(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 12,
              height: 1.25,
              color: const Color(0xFF344054),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  void _showCustomerSelection(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CustomersScreen(returnToPreviousScreen: true),
      ),
    );
  }

  void _showAddAddressDialog(BuildContext context, CartProvider cart) {
    final formKey = GlobalKey<FormState>();
    String label = 'Home';
    final addressLine1Ctrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final stateCtrl = TextEditingController();
    final pincodeCtrl = TextEditingController();
    final villageSearchCtrl = TextEditingController();
    int? selectedVillageId;
    String? selectedVillageName;
    Map<String, dynamic>? selectedVillageOption;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add New Address'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: label,
                    decoration: const InputDecoration(labelText: 'Label'),
                    items: ['Home', 'Shop', 'Office', 'Other']
                        .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                        .toList(),
                    onChanged: (val) => label = val!,
                  ),
                  TextFormField(
                    controller: addressLine1Ctrl,
                    decoration: const InputDecoration(
                      labelText: 'Address Line 1',
                    ),
                    validator: (v) => v!.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  Autocomplete<Map<String, dynamic>>(
                    optionsBuilder: (TextEditingValue textEditingValue) async {
                      if (textEditingValue.text.trim().length < 3) {
                        return const Iterable<Map<String, dynamic>>.empty();
                      }
                      return await _apiService.searchVillages(
                        textEditingValue.text.trim(),
                      );
                    },
                    displayStringForOption: (option) =>
                        '${option['village_name']} - ${option['pincode']}',
                    onSelected: (option) {
                      setState(() {
                        selectedVillageOption = option;
                        selectedVillageId = int.tryParse(
                          option['id']?.toString() ?? '',
                        );
                        selectedVillageName =
                            (option['village_name'] ?? option['name'])
                                ?.toString();
                        villageSearchCtrl.text =
                            option['village_name']?.toString() ?? '';
                        cityCtrl.text =
                            (option['district_name'] ??
                                    option['district'] ??
                                    option['city'] ??
                                    '')
                                .toString();
                        stateCtrl.text =
                            (option['state_name'] ?? option['state'] ?? '')
                                .toString();
                        pincodeCtrl.text = option['pincode']?.toString() ?? '';
                      });
                    },
                    fieldViewBuilder:
                        (context, controller, focusNode, onEditingComplete) {
                          return TextFormField(
                            controller: controller,
                            focusNode: focusNode,
                            onEditingComplete: onEditingComplete,
                            onChanged: (value) {
                              final selectedName =
                                  selectedVillageOption?['village_name'] ??
                                  selectedVillageOption?['name'];
                              if (selectedVillageId != null &&
                                  selectedName?.toString() != value) {
                                setState(() {
                                  selectedVillageId = null;
                                  selectedVillageName = null;
                                  selectedVillageOption = null;
                                  cityCtrl.clear();
                                  stateCtrl.clear();
                                  pincodeCtrl.clear();
                                });
                              }
                            },
                            decoration: const InputDecoration(
                              labelText: 'Search Village / Pincode',
                              prefixIcon: Icon(BootstrapIcons.search),
                            ),
                            validator: (_) => selectedVillageId == null
                                ? 'Select a village from the suggestions'
                                : null,
                          );
                        },
                    optionsViewBuilder: (context, onSelected, options) {
                      return Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 4.0,
                          borderRadius: BorderRadius.circular(12),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: 250,
                              maxWidth:
                                  MediaQuery.of(context).size.width -
                                  64, // Dialog width accounting
                            ),
                            child: ListView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              itemCount: options.length,
                              itemBuilder: (context, index) {
                                final option = options.elementAt(index);
                                return ListTile(
                                  title: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          option['village_name'] ??
                                              option['name'] ??
                                              '',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .secondaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          option['pincode'] ?? '',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSecondaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Text(
                                    'PO: ${option['post_so_name'] ?? '-'} · Taluka: ${option['taluka_name'] ?? '-'} · District: ${option['district_name'] ?? '-'} · State: ${option['state_name'] ?? '-'}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onTap: () => onSelected(option),
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  if (selectedVillageOption != null)
                    Card(
                      elevation: 0,
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.primary
                              .withValues(alpha: 0.2),
                        ),
                      ),
                      margin: const EdgeInsets.only(top: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  BootstrapIcons.geo_alt_fill,
                                  color: Theme.of(context).colorScheme.primary,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Selected Village Details',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(),
                            _buildDetailRow(
                              'Village',
                              selectedVillageOption!['village_name'] ??
                                  selectedVillageOption!['name'] ??
                                  '—',
                            ),
                            _buildDetailRow(
                              'Post Office',
                              selectedVillageOption!['post_so_name'] ??
                                  selectedVillageOption!['post_office'] ??
                                  '—',
                            ),
                            _buildDetailRow(
                              'Taluka',
                              selectedVillageOption!['taluka_name'] ??
                                  selectedVillageOption!['taluka'] ??
                                  '—',
                            ),
                            _buildDetailRow(
                              'District',
                              selectedVillageOption!['district_name'] ??
                                  selectedVillageOption!['district'] ??
                                  '—',
                            ),
                            _buildDetailRow(
                              'State',
                              selectedVillageOption!['state_name'] ??
                                  selectedVillageOption!['state'] ??
                                  '—',
                            ),
                            _buildDetailRow(
                              'Pincode',
                              selectedVillageOption!['pincode'] ?? '—',
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  formKey.currentState!.save();

                  final customerId = int.tryParse(
                    cart.selectedCustomer!['id']?.toString() ?? '',
                  );
                  if (customerId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Select a valid customer before adding an address.',
                        ),
                      ),
                    );
                    return;
                  }
                  final createdAddress = await _apiService
                      .createCustomerAddressRecord(customerId, {
                        'label': label,
                        'address_line_1': addressLine1Ctrl.text.trim(),
                        'village_id': selectedVillageId,
                        'village_name': selectedVillageName,
                        'city': cityCtrl.text.trim(),
                        'state': stateCtrl.text.trim(),
                        'pincode': pincodeCtrl.text.trim(),
                        'is_default': 1,
                        'from_customer_creation': true,
                      });

                  if (createdAddress != null && ctx.mounted) {
                    var refreshedCustomer = false;
                    try {
                      final selected = cart.selectedCustomer!;
                      final currentId = int.tryParse(
                        selected['id']?.toString() ?? '',
                      );
                      if (currentId != null) {
                        final details = await _apiService.getCustomer(
                          currentId,
                        );
                        final updated = <String, dynamic>{
                          ...selected,
                          ...?details,
                        };
                        final updatedAddresses = _addressesForCustomer(updated);
                        final createdId = int.tryParse(
                          createdAddress['id']?.toString() ?? '',
                        );
                        if (createdId != null &&
                            !updatedAddresses.any(
                              (address) => address['id'] == createdId,
                            )) {
                          for (final address in updatedAddresses) {
                            address['is_default'] = false;
                          }
                          updatedAddresses.add(createdAddress);
                        }
                        updated['addresses'] = updatedAddresses;
                        cart.setCustomer(updated);
                        setState(() {
                          _addressCustomerId = updated['id']?.toString();
                          _selectedAddressId =
                              createdId ?? _initialAddressId(updatedAddresses);
                        });
                        refreshedCustomer = updatedAddresses.isNotEmpty;
                      }
                    } catch (_) {
                      // Address creation succeeded; the customer can be refreshed from the selector.
                    }
                    if (!mounted || !ctx.mounted) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          refreshedCustomer ? 'Address added and selected.' : 'Address saved. Re-select the customer to refresh addresses.',
                        ),
                      ),
                    );
                  } else if (ctx.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to add address')),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _startCheckout(
    CartProvider cart,
    List<Map<String, dynamic>> addresses,
  ) async {
    void showMessage(String message) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }

    if (_isPlacingOrder) return;
    final customer = cart.selectedCustomer;
    if (customer == null) {
      showMessage('Please select a customer first');
      return;
    }
    if (_selectedAddressId == null) {
      showMessage('Please select a shipping address');
      return;
    }
    if (_selectedWarehouseId == null) {
      showMessage(_warehouseError ?? 'Please select an active warehouse.');
      return;
    }

    final selectedAddress = addresses.cast<Map<String, dynamic>?>().firstWhere(
      (address) => address?['id'] == _selectedAddressId,
      orElse: () => null,
    );
    final villageId = int.tryParse(
      selectedAddress?['village_id']?.toString() ?? '',
    );
    if (selectedAddress == null) {
      showMessage('Please select a valid customer address.');
      return;
    }
    if (villageId == null) {
      showMessage(
        'This address needs a village selected from the village lookup before checkout. Add a valid address or edit the customer address.',
      );
      return;
    }

    final customerId = int.tryParse(customer['id']?.toString() ?? '');
    if (customerId == null) {
      showMessage(
        'The selected customer record is invalid. Select the customer again.',
      );
      return;
    }
    final warehouse = _warehouses.cast<Map<String, dynamic>?>().firstWhere(
      (entry) =>
          int.tryParse(entry?['id']?.toString() ?? '') == _selectedWarehouseId,
      orElse: () => null,
    );
    if (warehouse == null) {
      showMessage(
        'The selected warehouse is no longer available. Reload warehouses and try again.',
      );
      return;
    }

    if (cart.items.isEmpty) {
      showMessage('Add products from the catalog before continuing.');
      return;
    }
    setState(() => _isPlacingOrder = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => OrderEntryScreen(
            customerId: customerId,
            api: _apiService,
            initialQuantities: {
              for (final item in cart.items.values)
                if (int.tryParse(item.product.id) != null)
                  int.parse(item.product.id): item.quantity,
            },
            initialWarehouseId: '$_selectedWarehouseId',
            initialShippingAddressId: '$_selectedAddressId',
            initialBillingAddressId: '$_selectedAddressId',
            onOrderRecorded: () {
              if (mounted) cart.clear();
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPlacingOrder = false);
    }
  }

  void _browseProducts() {
    if (widget.isRoot) {
      context.read<WorkspaceNavigation>().select(1);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CatalogScreen(apiService: _apiService),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);

    // Derived customer info
    final selectedCustomer = cart.selectedCustomer;
    final customerName = selectedCustomer != null
        ? [
            selectedCustomer['firstname'],
            selectedCustomer['lastname'],
          ].where((e) => e != null && e.toString().trim().isNotEmpty).join(' ')
        : null;

    final addresses = _addressesForCustomer(selectedCustomer);
    final customerId = selectedCustomer?['id']?.toString();
    if (_addressCustomerId != customerId ||
        !addresses.any((address) => address['id'] == _selectedAddressId)) {
      _addressCustomerId = customerId;
      _selectedAddressId = _initialAddressId(addresses);
    }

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
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
              ),
        title: const Text('Shopping Cart'),
        actions: [
          IconButton(
            tooltip: 'Add products',
            onPressed: _browseProducts,
            icon: const Icon(Icons.add_shopping_cart_outlined),
          ),
        ],
      ),
      body: WorkspaceBody(
        maxWidth: 1120,
        child: cart.items.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        BootstrapIcons.cart3,
                        size: 32,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Your cart is empty',
                      style: TextStyle(
                        fontSize: 19,
                        color: Color(0xFF182230),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add some products from the catalog',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: _browseProducts,
                      icon: const Icon(BootstrapIcons.box_seam),
                      label: const Text('Browse products'),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: cart.items.length,
                      itemBuilder: (ctx, i) {
                        final item = cart.items.values.toList()[i];
                        final p = item.product;
                        final hasStock = p.maxSelectableQuantity > 0;

                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(17),
                            side: const BorderSide(color: Color(0xFFE6E9F0)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    p.imageUrl,
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(
                                              width: 60,
                                              height: 60,
                                              color: Colors.grey.shade200,
                                              child: const Icon(
                                                BootstrapIcons.image,
                                                color: Colors.grey,
                                              ),
                                            ),
                                  ),
                                ),
                                const SizedBox(width: 12),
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
                                      Text(
                                        'SKU: ${p.sku}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          if (item.unitDiscount > 0)
                                            Text(
                                              '₹${item.unitPrice.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                decoration:
                                                    TextDecoration.lineThrough,
                                                color: Colors.grey.shade500,
                                                fontSize: 11,
                                              ),
                                            ),
                                          if (item.unitDiscount > 0)
                                            const SizedBox(width: 4),
                                          Text(
                                            '₹${(item.unitPrice - item.unitDiscount).toStringAsFixed(2)}',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const Spacer(),
                                          // Qty Controls
                                          Container(
                                            height: 32,
                                            width: 100,
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: Colors.grey.shade300,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(16),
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
                                                    size: 14,
                                                  ),
                                                  onPressed: () => cart
                                                      .removeSingleItem(p.id),
                                                  style: const ButtonStyle(
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                  ),
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(
                                                        minWidth: 32,
                                                        minHeight: 32,
                                                      ),
                                                  color: Colors.red,
                                                ),
                                                Text(
                                                  item.quantity.toString(),
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                    color: Colors.black,
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(
                                                    BootstrapIcons.plus,
                                                    size: 14,
                                                  ),
                                                  onPressed:
                                                      hasStock &&
                                                          item.quantity <
                                                              p.maxSelectableQuantity
                                                      ? () => cart.addItem(p)
                                                      : null,
                                                  style: const ButtonStyle(
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                  ),
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(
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
                                      if (item.totalTax > 0 ||
                                          item.unitDiscount > 0 ||
                                          true) ...[
                                        const SizedBox(height: 8),
                                        const Divider(height: 1),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            if (item.unitDiscount > 0)
                                              Text(
                                                'Discount: -₹${item.totalDiscount.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                  color: Colors.red,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            if (item.totalTax > 0)
                                              Text(
                                                'Tax (${p.taxRate}%): +₹${item.totalTax.toStringAsFixed(2)}',
                                                style: TextStyle(
                                                  color: Colors.grey.shade600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            if (item.unitDiscount <= 0 &&
                                                item.totalTax <= 0)
                                              Text(
                                                'Total',
                                                style: TextStyle(
                                                  color: Colors.grey.shade600,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            Text(
                                              '₹${item.total.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // Summary Box
                  Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.62,
                    ),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.shade200,
                          offset: const Offset(0, -4),
                          blurRadius: 10,
                        ),
                      ],
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    child: SafeArea(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            // Customer Selection
                            InkWell(
                              onTap: () => _showCustomerSelection(context),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  color: Colors.grey.shade50,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      BootstrapIcons.person_circle,
                                      color: selectedCustomer != null
                                          ? Theme.of(context)
                                                .colorScheme
                                                .primary
                                          : Colors.grey,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            selectedCustomer != null
                                                ? (customerName != null &&
                                                          customerName
                                                              .isNotEmpty
                                                      ? customerName
                                                      : 'Unknown Customer')
                                                : 'Select Customer',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: selectedCustomer != null
                                                  ? Colors.black
                                                  : Colors.grey.shade600,
                                            ),
                                          ),
                                          if (selectedCustomer != null)
                                            Text(
                                              selectedCustomer['phone'] ?? '',
                                              style: TextStyle(
                                                fontSize: 12,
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
                                          size: 20,
                                        ),
                                        style: const ButtonStyle(
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => cart.setCustomer(null),
                                      )
                                    else
                                      const Icon(
                                        BootstrapIcons.chevron_right,
                                        color: Colors.grey,
                                        size: 16,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            if (selectedCustomer != null) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                runSpacing: 6,
                                children: [
                                  const Text(
                                    'Shipping Address',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _showAddAddressDialog(context, cart),
                                    icon: const Icon(
                                      BootstrapIcons.plus_circle,
                                      size: 16,
                                    ),
                                    label: const Text('Add New'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (addresses.isEmpty)
                                const Text(
                                  'No addresses found. Please add a new address.',
                                  style: TextStyle(color: Colors.red),
                                )
                              else
                                RadioGroup<int>(
                                  groupValue: _selectedAddressId,
                                  onChanged: (value) => setState(
                                    () => _selectedAddressId = value,
                                  ),
                                  child: ListView.builder(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: addresses.length,
                                    itemBuilder: (context, index) {
                                      final addr = addresses[index];
                                      final isSelected =
                                          _selectedAddressId == addr['id'];
                                      return Card(
                                        elevation: isSelected ? 2 : 0,
                                        color: isSelected
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .primaryContainer
                                                  .withValues(alpha: 0.4)
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .surface,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          side: BorderSide(
                                            color: isSelected
                                                ? Theme.of(context)
                                                      .colorScheme
                                                      .primary
                                                : Theme.of(context)
                                                      .colorScheme
                                                      .outlineVariant,
                                          ),
                                        ),
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: InkWell(
                                          onTap: () => setState(
                                            () =>
                                                _selectedAddressId = addr['id'],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Radio<int>(value: addr['id']),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              '${addr['label'] ?? 'Shipping address'}',
                                                              style: const TextStyle(
                                                                color: Color(
                                                                  0xFF182230,
                                                                ),
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontSize: 14,
                                                              ),
                                                            ),
                                                          ),
                                                          if (addr['is_default'] ==
                                                                  true ||
                                                              addr['is_default'] ==
                                                                  1 ||
                                                              addr['is_default']
                                                                      ?.toString() ==
                                                                  '1')
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        8,
                                                                    vertical: 4,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color:
                                                                    Theme.of(
                                                                          context,
                                                                        )
                                                                        .colorScheme
                                                                        .primary
                                                                        .withValues(
                                                                          alpha:
                                                                              .09,
                                                                        ),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      8,
                                                                    ),
                                                              ),
                                                              child: Text(
                                                                'DEFAULT',
                                                                style: TextStyle(
                                                                  color: Theme.of(
                                                                    context,
                                                                  ).colorScheme.primary,
                                                                  fontSize: 9,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  letterSpacing:
                                                                      .4,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                      const Divider(height: 18),
                                                      LayoutBuilder(
                                                        builder: (context, constraints) {
                                                          const gap = 10.0;
                                                          final halfWidth =
                                                              (constraints
                                                                      .maxWidth -
                                                                  gap) /
                                                              2;
                                                          final fields =
                                                              <
                                                                (
                                                                  String,
                                                                  List<String>,
                                                                  bool,
                                                                )
                                                              >[
                                                                (
                                                                  'Address line 1',
                                                                  const [
                                                                    'address_line_1',
                                                                    'address',
                                                                  ],
                                                                  true,
                                                                ),
                                                                (
                                                                  'Address line 2',
                                                                  const [
                                                                    'address_line_2',
                                                                  ],
                                                                  true,
                                                                ),
                                                                (
                                                                  'Village',
                                                                  const [
                                                                    'village_name',
                                                                    'village',
                                                                  ],
                                                                  false,
                                                                ),
                                                                (
                                                                  'Post office',
                                                                  const [
                                                                    'post_so_name',
                                                                    'post_office',
                                                                    'post_office_name',
                                                                  ],
                                                                  false,
                                                                ),
                                                                (
                                                                  'Taluka',
                                                                  const [
                                                                    'taluka_name',
                                                                    'taluka',
                                                                  ],
                                                                  false,
                                                                ),
                                                                (
                                                                  'District',
                                                                  const [
                                                                    'district_name',
                                                                    'district',
                                                                  ],
                                                                  false,
                                                                ),
                                                                (
                                                                  'City',
                                                                  const [
                                                                    'city',
                                                                  ],
                                                                  false,
                                                                ),
                                                                (
                                                                  'State',
                                                                  const [
                                                                    'state_name',
                                                                    'state',
                                                                  ],
                                                                  false,
                                                                ),
                                                                (
                                                                  'PIN code',
                                                                  const [
                                                                    'pincode',
                                                                    'pin_code',
                                                                    'postal_code',
                                                                  ],
                                                                  false,
                                                                ),
                                                              ];
                                                          final details = fields
                                                              .map(
                                                                (
                                                                  field,
                                                                ) => _addressDetail(
                                                                  context,
                                                                  addr,
                                                                  field.$1,
                                                                  field.$2,
                                                                  field.$3
                                                                      ? constraints
                                                                            .maxWidth
                                                                      : halfWidth,
                                                                ),
                                                              )
                                                              .whereType<
                                                                Widget
                                                              >()
                                                              .toList();
                                                          return Wrap(
                                                            spacing: gap,
                                                            runSpacing: 7,
                                                            children: details,
                                                          );
                                                        },
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                            const SizedBox(height: 8),
                            if (_isLoadingWarehouses)
                              const LinearProgressIndicator()
                            else if (_warehouses.isEmpty)
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _warehouseError ??
                                          'No active warehouse available.',
                                      style: const TextStyle(color: Colors.red),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Retry loading warehouses',
                                    onPressed: _loadWarehouses,
                                    icon: const Icon(
                                      BootstrapIcons.arrow_clockwise,
                                    ),
                                  ),
                                ],
                              )
                            else
                              DropdownButtonFormField<int>(
                                initialValue: _selectedWarehouseId,
                                decoration: const InputDecoration(
                                  labelText: 'Warehouse',
                                  prefixIcon: Icon(BootstrapIcons.building),
                                  border: OutlineInputBorder(),
                                ),
                                items: _warehouses
                                    .map((warehouse) {
                                      final id = int.tryParse(
                                        warehouse['id']?.toString() ?? '',
                                      );
                                      if (id == null) return null;
                                      return DropdownMenuItem<int>(
                                        value: id,
                                        child: Text(
                                          warehouse['name']?.toString() ??
                                              'Warehouse $id',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    })
                                    .whereType<DropdownMenuItem<int>>()
                                    .toList(),
                                onChanged: (value) => setState(
                                  () => _selectedWarehouseId = value,
                                ),
                              ),
                            if (_warehouseError != null &&
                                _warehouses.isNotEmpty)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _warehouseError!,
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Subtotal',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                                Text(
                                  '₹${cart.subtotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                const Text(
                                  'Discount',
                                  style: TextStyle(color: Colors.red),
                                ),
                                Text(
                                  '-₹${cart.totalDiscount.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Estimated Tax',
                                  style: TextStyle(color: Colors.grey.shade600),
                                ),
                                Text(
                                  '+₹${cart.totalTax.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1),
                            ),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                const Text(
                                  'Estimated total',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '₹${cart.totalAmount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Final prices, stock, offers, coupons and wallet use are confirmed in Create Order.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isPlacingOrder
                                    ? null
                                    : () => _startCheckout(cart, addresses),
                                style: ElevatedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  backgroundColor: Theme.of(context)
                                      .colorScheme
                                      .primary,
                                  foregroundColor: Colors.white,
                                ),
                                child: _isPlacingOrder
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Continue to create order',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
