import '../components/workspace/workspace_body.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import '../providers/cart_provider.dart';
import '../theme/app_theme.dart';
import '../features/order_entry/order_entry_screen.dart';

class CustomersScreen extends StatefulWidget {
  final bool returnToPreviousScreen;
  final Map<String, dynamic>? initialCustomer;

  const CustomersScreen({
    super.key,
    this.returnToPreviousScreen = false,
    this.initialCustomer,
  });

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.initialCustomer != null) {
      _customers = [widget.initialCustomer!];
      _hasSearched = true;
      _populateForm(widget.initialCustomer!);
      _isEditingCustomer = true;
    }
  }

  final _searchController = TextEditingController();
  List<dynamic>? _customers;
  bool _isLoading = false;
  bool _hasSearched = false;
  bool _isCreating = false;
  bool _isEditingCustomer = false;
  String? _searchError;
  int _searchRequestId = 0;
  int _selectedCustomerIndex = 0;

  // Form Controllers
  final _firstNameController = TextEditingController();
  final _middleNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _alternateMobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _relativeNameController = TextEditingController();
  final _relativePhoneController = TextEditingController();
  final _companyController = TextEditingController();
  final _gstController = TextEditingController();
  final _panController = TextEditingController();
  final _taxNoController = TextEditingController();
  final _landAreaController = TextEditingController();
  final _creditLimitController = TextEditingController();
  final _creditDaysController = TextEditingController();
  final _aadhaarController = TextEditingController();
  final _internalNotesController = TextEditingController();

  String _category = 'individual';
  bool _kycCompleted = false;
  String _customerStatus = 'active';

  // Address Fields
  List<dynamic> _customerAddresses = [];
  List<Map<String, dynamic>> _editingAddresses = [];
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _villageSearchController = TextEditingController();
  String _addressLabel = 'Home';
  int? _selectedVillageId;
  String? _selectedVillageName;
  Map<String, dynamic>? _selectedVillageOption;

  String? _selectedLandUnit;
  List<String> _selectedCrops = [];
  List<String> _selectedIrrigationTypes = [];

  final List<String> _landUnits = [
    'Acre',
    'Hectare',
    'Bigha',
    'Guntha',
    'Kanal',
    'Marla',
  ];
  final List<String> _availableCrops = [
    'Wheat',
    'Rice',
    'Cotton',
    'Sugarcane',
    'Maize',
    'Soybean',
    'Gram',
    'Mustard',
    'Bajra',
    'Jowar',
  ];
  final List<String> _availableIrrigationTypes = [
    'Drip',
    'Sprinkler',
    'Canal',
    'Tube Well',
    'Rainfed',
    'River Pump',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _alternateMobileController.dispose();
    _emailController.dispose();
    _relativeNameController.dispose();
    _relativePhoneController.dispose();
    _companyController.dispose();
    _gstController.dispose();
    _panController.dispose();
    _taxNoController.dispose();
    _landAreaController.dispose();
    _creditLimitController.dispose();
    _creditDaysController.dispose();
    _aadhaarController.dispose();
    _internalNotesController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _villageSearchController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    if (query.length != 10 || !RegExp(r'^[0-9]+$').hasMatch(query)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 10-digit mobile number'),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _customers = null;
      _searchError = null;
    });
    final requestId = ++_searchRequestId;

    try {
      final results = await ApiService().searchOrderCustomers(query);
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _customers = results;
        _isLoading = false;
        _selectedCustomerIndex = 0;

        if (_customers!.isNotEmpty) {
          _populateForm(_customers!.first);
        } else {
          _clearForm();
          _phoneController.text = query;
        }
      });
    } catch (e) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _customers = null;
        _isLoading = false;
        _searchError =
            'Could not search customers. Check your connection and try again.';
      });
    }
  }

  List<dynamic> _addressesFromCustomer(Map<String, dynamic> customer) {
    dynamic value =
        customer['addresses'] ??
        customer['customer_addresses'] ??
        customer['customerAddresses'] ??
        customer['shipping_addresses'] ??
        customer['shippingAddresses'] ??
        customer['address'];
    if (value is Map &&
        (value['data'] is List ||
            value['addresses'] is List ||
            value['results'] is List)) {
      value = value['data'] ?? value['addresses'] ?? value['results'];
    }
    if (value is List) return value.whereType<Map>().toList();
    if (value is Map) return [value];
    return [];
  }

  Future<void> _refreshSelectedCustomerDetails(
    int requestId,
    int customerIndex,
  ) async {
    if (_customers == null || customerIndex >= _customers!.length) return;
    final current = Map<String, dynamic>.from(
      _customers![customerIndex] as Map,
    );
    final customerId = int.tryParse(current['id']?.toString() ?? '');
    if (customerId == null) return;
    final details = await ApiService().getCustomer(customerId);
    if (!mounted ||
        details == null ||
        requestId != _searchRequestId ||
        _selectedCustomerIndex != customerIndex ||
        _customers == null ||
        _customers![customerIndex]['id']?.toString() != customerId.toString()) {
      return;
    }
    final merged = <String, dynamic>{...current, ...details};
    final detailedAddresses = _addressesFromCustomer(details);
    final searchedAddresses = _addressesFromCustomer(current);
    merged['addresses'] = detailedAddresses.isNotEmpty
        ? detailedAddresses
        : searchedAddresses;
    setState(() {
      final customers = List<dynamic>.from(_customers!);
      customers[customerIndex] = merged;
      _customers = customers;
      _populateForm(merged);
    });
  }

  Future<void> _openCatalogWithCustomer(Map<String, dynamic> customer) async {
    if (!widget.returnToPreviousScreen) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrderEntryScreen(
            customerId: int.parse(customer['id'].toString()),
          ),
        ),
      );
      return;
    }
    final cart = context.read<CartProvider>();
    final existingId = cart.selectedCustomer?['id']?.toString();
    final nextId = customer['id']?.toString();
    if (cart.items.isNotEmpty && existingId != null && existingId != nextId) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Start an order for another customer?'),
          content: const Text(
            'Your cart has items for a different customer. Clear those items before continuing?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep cart'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Clear and continue'),
            ),
          ],
        ),
      );
      if (!mounted || discard != true) return;
      cart.clear();
    }
    cart.setCustomer(customer);
    Navigator.pop(context);
  }

  Future<bool> _confirmDiscardCustomerEdit() async {
    if (!_isEditingCustomer || _isCreating) return !_isCreating;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Discard customer changes?'),
            content: const Text(
              'Your edits have not been saved. Leave this screen and discard them?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Keep editing'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Discard changes'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _startNewSearch() async {
    if (!await _confirmDiscardCustomerEdit() || !mounted) return;
    _searchRequestId++;
    setState(() {
      _searchController.clear();
      _customers = null;
      _hasSearched = false;
      _searchError = null;
      _selectedCustomerIndex = 0;
      _isEditingCustomer = false;
      _clearForm();
    });
  }

  void _startEditingCustomer() {
    if (_customers == null || _customers!.isEmpty) return;
    setState(() {
      _populateForm(
        Map<String, dynamic>.from(_customers![_selectedCustomerIndex] as Map),
      );
      _isEditingCustomer = true;
    });
  }

  void _cancelCustomerEdit() {
    if (_customers == null || _customers!.isEmpty) return;
    setState(() {
      _populateForm(
        Map<String, dynamic>.from(_customers![_selectedCustomerIndex] as Map),
      );
      _isEditingCustomer = false;
    });
  }

  Future<void> _saveCustomer() async {
    if (_customers == null || _customers!.isEmpty) return;
    final customer = Map<String, dynamic>.from(
      _customers![_selectedCustomerIndex] as Map,
    );
    final customerId = int.tryParse(customer['id']?.toString() ?? '');
    if (customerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This customer record has no valid ID.')),
      );
      return;
    }
    if (_editingAddresses.any(
      (address) => (address['address_line_1']?.toString().trim() ?? '').isEmpty,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Address Line 1 is required for each address.'),
        ),
      );
      return;
    }
    final phone = _phoneController.text.trim();
    if (_firstNameController.text.trim().isEmpty ||
        _lastNameController.text.trim().isEmpty ||
        phone.length != 10 ||
        !RegExp(r'^[0-9]+$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter first name, last name, and a valid 10-digit mobile number.',
          ),
        ),
      );
      return;
    }

    setState(() => _isCreating = true);
    final payload = <String, dynamic>{
      'firstname': _firstNameController.text.trim(),
      'middlename': _middleNameController.text.trim(),
      'lastname': _lastNameController.text.trim(),
      'phone': phone,
      'alternatemobile': _alternateMobileController.text.trim(),
      'email': _emailController.text.trim(),
      'relative_name': _relativeNameController.text.trim(),
      'relative_phone': _relativePhoneController.text.trim(),
      'category': _category,
      'company_name': _companyController.text.trim(),
      'gst_no': _gstController.text.trim(),
      'pan_no': _panController.text.trim(),
      'tax_no': _taxNoController.text.trim(),
      'land_area': _landAreaController.text.trim(),
      'land_unit': _selectedLandUnit ?? 'acre',
      'crops': _selectedCrops,
      'irrigation_type': _selectedIrrigationTypes,
      'credit_limit': _creditLimitController.text.trim(),
      'credit_days': _creditDaysController.text.trim(),
      'aadhaar_last4': _aadhaarController.text.trim(),
      'internal_notes': _internalNotesController.text.trim(),
      'kyc_completed': _kycCompleted,
      'status': _customerStatus,
      'type': customer['type'] ?? 'customer',
    };

    try {
      final updated = await ApiService().updateCustomer(customerId, payload);
      var failedAddresses = 0;
      for (final address in _editingAddresses) {
        final line1 = address['address_line_1']?.toString().trim() ?? '';
        if (line1.isEmpty) continue;
        final addressPayload = <String, dynamic>{
          'label': address['label'] ?? 'Home',
          'address_line_1': line1,
          'address_line_2': address['address_line_2'] ?? '',
          'village_id': address['village_id'] ?? address['village']?['id'],
          'village_name':
              address['village_name'] ?? address['village']?['village_name'],
          'city': address['city'] ?? '',
          'state': address['state'] ?? '',
          'pincode': address['pincode'] ?? '',
          'is_default':
              address['is_default'] == true || address['is_default'] == 1,
        };
        final addressId = int.tryParse(address['id']?.toString() ?? '');
        final saved = addressId == null
            ? await ApiService().createCustomerAddress(
                customerId,
                addressPayload,
              )
            : await ApiService().updateCustomerAddress(
                customerId,
                addressId,
                addressPayload,
              );
        if (!saved) failedAddresses++;
      }

      var updatedRecord = <String, dynamic>{
        ...customer,
        ...payload,
        ...updated,
        'addresses': _editingAddresses,
      };
      try {
        final matches = await ApiService().searchCustomers(phone);
        for (final match in matches.whereType<Map>()) {
          if (match['id']?.toString() == customerId.toString()) {
            updatedRecord = <String, dynamic>{
              ...updatedRecord,
              ...Map<String, dynamic>.from(match),
            };
            break;
          }
        }
      } catch (_) {
        // Keep the saved values in the profile if refreshing the record fails.
      }

      if (!mounted) return;
      setState(() {
        final nextCustomers = List<dynamic>.from(_customers!);
        nextCustomers[_selectedCustomerIndex] = updatedRecord;
        _customers = nextCustomers;
        _populateForm(updatedRecord);
        _isEditingCustomer = failedAddresses > 0;
        _isCreating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failedAddresses == 0
                ? 'Customer details saved.'
                : 'Customer details saved, but $failedAddresses address update(s) failed. Review and retry.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isCreating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save customer changes: $error')),
      );
    }
  }

  void _clearForm() {
    _firstNameController.clear();
    _middleNameController.clear();
    _lastNameController.clear();
    _phoneController.clear();
    _alternateMobileController.clear();
    _emailController.clear();
    _relativeNameController.clear();
    _relativePhoneController.clear();
    _companyController.clear();
    _gstController.clear();
    _panController.clear();
    _taxNoController.clear();
    _landAreaController.clear();
    _creditLimitController.clear();
    _creditDaysController.clear();
    _aadhaarController.clear();
    _internalNotesController.clear();
    _category = 'individual';
    _kycCompleted = false;
    _addressLine1Controller.clear();
    _addressLine2Controller.clear();
    _cityController.clear();
    _stateController.clear();
    _pincodeController.clear();
    _villageSearchController.clear();
    _selectedVillageId = null;
    _selectedVillageName = null;
    _selectedVillageOption = null;
    _addressLabel = 'Home';
    _customerAddresses = [];
    _editingAddresses = [];
    _selectedLandUnit = null;
    _selectedCrops = [];
    _selectedIrrigationTypes = [];
    _customerStatus = 'active';
  }

  void _populateForm(Map<String, dynamic> c) {
    _customerAddresses = [];
    _addressLine1Controller.clear();
    _addressLine2Controller.clear();
    _cityController.clear();
    _stateController.clear();
    _pincodeController.clear();
    _selectedVillageId = null;
    _selectedVillageName = null;
    _selectedVillageOption = null;
    final customerAddresses = _addressesFromCustomer(c);
    _editingAddresses = customerAddresses.isNotEmpty
        ? customerAddresses
              .whereType<Map>()
              .map((address) => Map<String, dynamic>.from(address))
              .toList()
        : <Map<String, dynamic>>[];
    _firstNameController.text = c['firstname'] ?? '';
    _middleNameController.text = c['middlename'] ?? '';
    _lastNameController.text = c['lastname'] ?? '';
    _phoneController.text = c['phone'] ?? '';
    _alternateMobileController.text = c['alternatemobile'] ?? '';
    _emailController.text = c['email'] ?? '';
    _relativeNameController.text = c['relative_name'] ?? '';
    _relativePhoneController.text = c['relative_phone'] ?? '';

    _category = c['category'] ?? 'individual';
    _companyController.text = c['company_name'] ?? '';
    _gstController.text = c['gst_no'] ?? '';
    _panController.text = c['pan_no'] ?? '';
    _taxNoController.text = c['tax_no'] ?? '';

    _landAreaController.text = c['land_area']?.toString() ?? '';

    // Ensure selected land unit matches exactly with the list or is null
    String? rawUnit = c['land_unit']?.toString().toLowerCase();
    if (rawUnit != null) {
      _selectedLandUnit = _landUnits.cast<String?>().firstWhere(
        (e) => e!.toLowerCase() == rawUnit,
        orElse: () => null,
      );
    } else {
      _selectedLandUnit = null;
    }
    if (c['crops'] != null && c['crops'] is List) {
      _selectedCrops = List<String>.from(c['crops'].map((e) => e.toString()));
    } else if (c['crops'] != null && c['crops'] is String) {
      _selectedCrops = c['crops']
          .toString()
          .split(',')
          .map((e) => e.trim())
          .toList();
    } else {
      _selectedCrops = [];
    }

    if (c['irrigation_type'] != null && c['irrigation_type'] is List) {
      _selectedIrrigationTypes = List<String>.from(
        c['irrigation_type'].map((e) => e.toString()),
      );
    } else if (c['irrigation_type'] != null && c['irrigation_type'] is String) {
      _selectedIrrigationTypes = c['irrigation_type']
          .toString()
          .split(',')
          .map((e) => e.trim())
          .toList();
    } else {
      _selectedIrrigationTypes = [];
    }

    _creditLimitController.text = c['credit_limit']?.toString() ?? '';
    _creditDaysController.text = c['credit_days']?.toString() ?? '';
    _aadhaarController.text = c['aadhaar_last4']?.toString() ?? '';
    _internalNotesController.text = c['internal_notes'] ?? '';
    _kycCompleted = c['kyc_completed'] == 1 || c['kyc_completed'] == true;
    final status = c['status']?.toString().toLowerCase();
    _customerStatus = status == 'inactive' || status == '0'
        ? 'inactive'
        : 'active';

    if (customerAddresses.isNotEmpty) {
      _customerAddresses = List<dynamic>.from(customerAddresses);
      if (_customerAddresses.isNotEmpty) {
        final firstAddress = _customerAddresses.first;
        if (firstAddress is Map) {
          final addr = Map<String, dynamic>.from(firstAddress);
          _addressLabel = addr['label'] ?? 'Home';
          _addressLine1Controller.text = addr['address_line_1'] ?? '';
          _addressLine2Controller.text = addr['address_line_2'] ?? '';
          _cityController.text = addr['city'] ?? '';
          _stateController.text = addr['state'] ?? '';
          _pincodeController.text = addr['pincode'] ?? '';

          if (addr['village'] is Map) {
            _selectedVillageOption = Map<String, dynamic>.from(addr['village']);
            _selectedVillageId = addr['village']['id'];
            _selectedVillageName =
                addr['village']['village_name'] ?? addr['village']['name'];
          }
        }
      }
    }
  }

  Future<void> _createCustomer() async {
    final phone = _phoneController.text.trim();
    if (_firstNameController.text.trim().isEmpty ||
        _lastNameController.text.trim().isEmpty ||
        phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('First Name, Last Name, and Phone are required'),
        ),
      );
      return;
    }

    if (phone.length != 10 || !RegExp(r'^[0-9]+$').hasMatch(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number must be exactly 10 digits')),
      );
      return;
    }

    setState(() => _isCreating = true);

    Map<String, dynamic> payload = {
      'firstname': _firstNameController.text.trim(),
      'middlename': _middleNameController.text.trim(),
      'lastname': _lastNameController.text.trim(),
      'phone': phone,
      'alternatemobile': _alternateMobileController.text.trim(),
      'email': _emailController.text.trim(),
      'relative_name': _relativeNameController.text.trim(),
      'relative_phone': _relativePhoneController.text.trim(),
      'category': _category,
      'company_name': _companyController.text.trim(),
      'gst_no': _gstController.text.trim(),
      'pan_no': _panController.text.trim(),
      'tax_no': _taxNoController.text.trim(),
      'land_area': _landAreaController.text.trim(),
      'land_unit': _selectedLandUnit ?? 'acre',
      'crops': _selectedCrops.isNotEmpty ? _selectedCrops : null,
      'irrigation_type': _selectedIrrigationTypes.isNotEmpty
          ? _selectedIrrigationTypes
          : null,
      'credit_limit': _creditLimitController.text.trim(),
      'credit_days': _creditDaysController.text.trim(),
      'aadhaar_last4': _aadhaarController.text.trim(),
      'internal_notes': _internalNotesController.text.trim(),
      'kyc_completed': _kycCompleted,
      'status': _customerStatus,
      'type': 'customer',
    };

    // Remove empty fields to avoid API issues
    payload.removeWhere((key, value) => value == null || value == '');

    Map<String, dynamic>? newCustomer;
    var addressSaved = true;
    try {
      newCustomer = await ApiService().createCustomer(payload);

      if (newCustomer != null) {
        newCustomer = <String, dynamic>{...payload, ...newCustomer};
      }

      if (newCustomer != null &&
          _addressLine1Controller.text.trim().isNotEmpty) {
        final createdCustomerId = newCustomer['id']?.toString();
        final customerId = int.tryParse(createdCustomerId ?? '');
        if (customerId == null) {
          addressSaved = false;
        } else {
          final addrPayload = {
            'label': _addressLabel,
            'address_line_1': _addressLine1Controller.text.trim(),
            'address_line_2': _addressLine2Controller.text.trim(),
            'village_id': _selectedVillageId,
            'village_name': _selectedVillageName,
            'city': _cityController.text.trim(),
            'state': _stateController.text.trim(),
            'pincode': _pincodeController.text.trim(),
            'is_default': true,
          }..removeWhere((key, value) => value == null || value == '');
          addressSaved = await ApiService().createCustomerAddress(
            customerId,
            addrPayload,
          );
          if (addressSaved) {
            try {
              final matches = await ApiService().searchCustomers(phone);
              for (final match in matches.whereType<Map>()) {
                if (match['id']?.toString() == createdCustomerId) {
                  newCustomer = <String, dynamic>{
                    ...payload,
                    ...Map<String, dynamic>.from(match),
                  };
                  break;
                }
              }
            } catch (_) {
              // Customer creation succeeded; checkout can add or refresh the address later.
            }
          }
        }
      }
    } catch (_) {
      addressSaved = false;
    }

    if (mounted) {
      setState(() => _isCreating = false);
      if (newCustomer != null) {
        setState(() {
          _customers = [newCustomer];
          _selectedCustomerIndex = 0;
          _hasSearched = true;
          _searchError = null;
          _populateForm(newCustomer!);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              addressSaved ? 'Customer created. You can start an order now.' : 'Customer created, but the address could not be saved. Add an address at checkout.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to create customer')),
        );
      }
    }
  }

  Widget _responsiveFields(List<Widget> fields) => LayoutBuilder(
    builder: (context, bounds) => bounds.maxWidth < 440
        ? Column(
            children: [
              for (var i = 0; i < fields.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                fields[i],
              ],
            ],
          )
        : Row(
            children: [
              for (var i = 0; i < fields.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: fields[i]),
              ],
            ],
          ),
  );

  Widget _buildSectionTitle(String title) {
    final icon = switch (title) {
      'Basic Identity' => Icons.badge_outlined,
      'Contact Channels' => Icons.call_outlined,
      'Business & Compliance' => Icons.business_outlined,
      'Addresses' => Icons.location_on_outlined,
      'Agriculture Details' => Icons.grass_outlined,
      _ => Icons.notes_outlined,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withAlpha(14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Text(title, style: Theme.of(context).textTheme.titleSmall),
          ),
          const SizedBox(width: 12),
          Expanded(child: Container(height: 1, color: AppTheme.border)),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, dynamic value) {
    if (value == null || value.toString().trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: MediaQuery.sizeOf(context).width < 600
          ? double.infinity
          : ((MediaQuery.sizeOf(context).width - 128) / 2)
                .clamp(0, 440)
                .toDouble(),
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
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ],
      ),
    );
  }

  void _showMultiSelectDialog(
    String title,
    List<String> options,
    List<String> selectedItems,
    Function(List<String>) onConfirm,
  ) {
    List<String> tempSelected = List.from(selectedItems);
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: ListBody(
                  children: options.map((option) {
                    return CheckboxListTile(
                      value: tempSelected.contains(option),
                      title: Text(option),
                      onChanged: (bool? value) {
                        setStateDialog(() {
                          if (value == true) {
                            tempSelected.add(option);
                          } else {
                            tempSelected.remove(option);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    onConfirm(tempSelected);
                    Navigator.pop(context);
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCreateForm({bool isViewOnly = false}) {
    final profileData =
        _customers != null &&
            _selectedCustomerIndex >= 0 &&
            _selectedCustomerIndex < _customers!.length &&
            _customers![_selectedCustomerIndex] is Map
        ? Map<String, dynamic>.from(_customers![_selectedCustomerIndex] as Map)
        : <String, dynamic>{};

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isViewOnly
                      ? BootstrapIcons.person_badge
                      : BootstrapIcons.person_plus,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isViewOnly
                            ? 'Customer profile'
                            : _isEditingCustomer
                            ? 'Edit customer'
                            : 'Create customer',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isViewOnly
                            ? 'Contact, addresses and account details'
                            : 'Keep customer information up to date',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Name Fields
            _buildSectionTitle('Basic Identity'),
            LayoutBuilder(
              builder: (context, bounds) {
                final fields = [
                  _buildTextField(
                    _firstNameController,
                    'First *',
                    icon: BootstrapIcons.person,
                    readOnly: isViewOnly,
                  ),
                  _buildTextField(
                    _middleNameController,
                    'Middle',
                    readOnly: isViewOnly,
                  ),
                  _buildTextField(
                    _lastNameController,
                    'Last *',
                    readOnly: isViewOnly,
                  ),
                ];
                return bounds.maxWidth < 440
                    ? Column(
                        children: [
                          for (final field in fields)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: field,
                            ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: fields[0]),
                          const SizedBox(width: 12),
                          Expanded(child: fields[1]),
                          const SizedBox(width: 12),
                          Expanded(child: fields[2]),
                        ],
                      );
              },
            ),

            const SizedBox(height: 12),
            _buildSectionTitle('Contact Channels'),
            _responsiveFields([
              _buildTextField(
                _phoneController,
                'Mobile *',
                icon: BootstrapIcons.telephone,
                isPhone: true,
                readOnly: isViewOnly || !_isEditingCustomer,
              ),
              _buildTextField(
                _alternateMobileController,
                'Alt Mobile',
                isPhone: true,
                readOnly: isViewOnly,
              ),
            ]),
            const SizedBox(height: 12),
            _buildTextField(
              _emailController,
              'Email Address',
              icon: BootstrapIcons.envelope,
              isEmail: true,
              readOnly: isViewOnly,
            ),
            const SizedBox(height: 12),
            _responsiveFields([
              _buildTextField(
                _relativeNameController,
                'Relative Name',
                readOnly: isViewOnly,
              ),
              _buildTextField(
                _relativePhoneController,
                'Rel. Phone',
                isPhone: true,
                readOnly: isViewOnly,
              ),
            ]),
            const SizedBox(height: 12),
            _buildSectionTitle('Business & Compliance'),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _category,
              decoration: InputDecoration(
                labelText: 'Category',
                prefixIcon: const Icon(BootstrapIcons.briefcase),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'individual',
                  child: Text('Individual'),
                ),
                DropdownMenuItem(value: 'business', child: Text('Business')),
              ],
              onChanged: isViewOnly
                  ? null
                  : (val) {
                      setState(() => _category = val ?? 'individual');
                    },
            ),
            if (_category == 'business') ...[
              const SizedBox(height: 12),
              _buildTextField(
                _companyController,
                'Company Name',
                icon: BootstrapIcons.building,
                readOnly: isViewOnly,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildTextField(
                      _gstController,
                      'GST Number',
                      readOnly: isViewOnly,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildTextField(
                      _panController,
                      'PAN Number',
                      readOnly: isViewOnly,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildTextField(
                _taxNoController,
                'Tax Number',
                readOnly: isViewOnly,
              ),
            ],
            const SizedBox(height: 12),
            _buildTextField(
              _aadhaarController,
              'Aadhaar Last 4',
              maxLength: 4,
              isNumber: true,
              readOnly: isViewOnly,
            ),
            SwitchListTile(
              title: const Text('KYC Completed?'),
              value: _kycCompleted,
              onChanged: isViewOnly
                  ? null
                  : (val) => setState(() => _kycCompleted = val),
            ),
            if (_isEditingCustomer) ...[
              DropdownButtonFormField<String>(
                initialValue: _customerStatus,
                decoration: const InputDecoration(
                  labelText: 'Customer Status',
                  prefixIcon: Icon(BootstrapIcons.person_check),
                ),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('Active')),
                  DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                ],
                onChanged: (value) =>
                    setState(() => _customerStatus = value ?? 'active'),
              ),
            ],

            const SizedBox(height: 12),
            _buildSectionTitle('Addresses'),
            if (isViewOnly) ...[
              if (_customerAddresses.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.0),
                  child: Text(
                    'No addresses found.',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              else
                ..._customerAddresses.map((addr) => _buildAddressCard(addr)),
            ] else if (_isEditingCustomer) ...[
              if (_editingAddresses.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    'No saved addresses. Add an address for this customer.',
                    style: TextStyle(color: Colors.blueGrey),
                  ),
                ),
              ...List.generate(
                _editingAddresses.length,
                _buildEditableAddressCard,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    if (_editingAddresses.isEmpty) {
                      _editingAddresses.add({
                        'label': 'Home',
                        'address_line_1': '',
                        'address_line_2': '',
                        'village_name': '',
                        'city': '',
                        'state': '',
                        'pincode': '',
                        'is_default': true,
                      });
                    } else {
                      _editingAddresses.add({
                        'label': 'Other',
                        'address_line_1': '',
                        'address_line_2': '',
                        'village_name': '',
                        'city': '',
                        'state': '',
                        'pincode': '',
                        'is_default': false,
                      });
                    }
                  }),
                  icon: const Icon(BootstrapIcons.plus_circle),
                  label: const Text('Add address'),
                ),
              ),
            ] else ...[
              DropdownButtonFormField<String>(
                initialValue: _addressLabel,
                decoration: InputDecoration(
                  labelText: 'Address Label',
                  prefixIcon: const Icon(BootstrapIcons.geo),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: ['Home', 'Farm', 'Office', 'Other']
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: isViewOnly
                    ? null
                    : (val) => setState(() => _addressLabel = val ?? 'Home'),
              ),
              const SizedBox(height: 12),
              _buildTextField(
                _addressLine1Controller,
                'Address Line 1',
                icon: BootstrapIcons.house,
                readOnly: isViewOnly,
              ),
              const SizedBox(height: 12),
              _buildTextField(
                _addressLine2Controller,
                'Address Line 2',
                readOnly: isViewOnly,
              ),
              const SizedBox(height: 12),
              if (!isViewOnly)
                Autocomplete<Map<String, dynamic>>(
                  optionsBuilder: (TextEditingValue textEditingValue) async {
                    if (textEditingValue.text.length < 3) {
                      return const Iterable<Map<String, dynamic>>.empty();
                    }
                    return await ApiService().searchVillages(
                      textEditingValue.text,
                    );
                  },
                  displayStringForOption: (option) =>
                      '${option['village_name']} - ${option['pincode']}',
                  onSelected: (option) {
                    setState(() {
                      _selectedVillageOption = option;
                      _selectedVillageId = option['id'];
                      _selectedVillageName =
                          option['village_name'] ?? option['name'];
                      _villageSearchController.text =
                          option['village_name'] ?? '';
                      _cityController.text =
                          option['district_name'] ??
                          option['district'] ??
                          option['city'] ??
                          '';
                      _stateController.text =
                          option['state_name'] ?? option['state'] ?? '';
                      _pincodeController.text = option['pincode'] ?? '';
                    });
                  },
                  fieldViewBuilder:
                      (context, controller, focusNode, onEditingComplete) {
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          onEditingComplete: onEditingComplete,
                          decoration: InputDecoration(
                            labelText: 'Search Village / Pincode',
                            prefixIcon: Icon(
                              BootstrapIcons.search,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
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
                                32, // Accounting for page padding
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
                                        borderRadius: BorderRadius.circular(12),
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
              if (_selectedVillageOption != null)
                Card(
                  elevation: 0,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest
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
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        _buildDetailRow(
                          context,
                          'Village',
                          _selectedVillageOption!['village_name'] ??
                              _selectedVillageOption!['name'] ??
                              '—',
                        ),
                        _buildDetailRow(
                          context,
                          'Post Office',
                          _selectedVillageOption!['post_so_name'] ??
                              _selectedVillageOption!['post_office'] ??
                              '—',
                        ),
                        _buildDetailRow(
                          context,
                          'Taluka',
                          _selectedVillageOption!['taluka_name'] ??
                              _selectedVillageOption!['taluka'] ??
                              '—',
                        ),
                        _buildDetailRow(
                          context,
                          'District',
                          _selectedVillageOption!['district_name'] ??
                              _selectedVillageOption!['district'] ??
                              '—',
                        ),
                        _buildDetailRow(
                          context,
                          'State',
                          _selectedVillageOption!['state_name'] ??
                              _selectedVillageOption!['state'] ??
                              '—',
                        ),
                        _buildDetailRow(
                          context,
                          'Pincode',
                          _selectedVillageOption!['pincode'] ?? '—',
                        ),
                      ],
                    ),
                  ),
                )
              else if (_cityController.text.isNotEmpty) ...[
                if (!isViewOnly) const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        _cityController,
                        'City',
                        icon: BootstrapIcons.building,
                        readOnly: isViewOnly,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTextField(
                        _stateController,
                        'State',
                        icon: BootstrapIcons.map,
                        readOnly: isViewOnly,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildTextField(
                  _pincodeController,
                  'Pincode',
                  isNumber: true,
                  readOnly: isViewOnly,
                ),
              ],
            ],

            const SizedBox(height: 12),
            _buildSectionTitle('Agriculture Profile'),
            LayoutBuilder(
              builder: (context, bounds) {
                final area = _buildTextField(
                  _landAreaController,
                  'Land Area',
                  isNumber: true,
                  readOnly: isViewOnly,
                );
                final unit = DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedLandUnit,
                  decoration: InputDecoration(
                    labelText: 'Land Unit',
                    prefixIcon: Icon(
                      BootstrapIcons.map,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  items: _landUnits
                      .map(
                        (u) => DropdownMenuItem(
                          value: u,
                          child: Text(u, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: isViewOnly
                      ? null
                      : (value) => setState(() => _selectedLandUnit = value),
                );
                return bounds.maxWidth < 440
                    ? Column(children: [area, const SizedBox(height: 12), unit])
                    : Row(
                        children: [
                          Expanded(child: area),
                          const SizedBox(width: 12),
                          Expanded(child: unit),
                        ],
                      );
              },
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: isViewOnly
                  ? null
                  : () => _showMultiSelectDialog(
                      'Select Crops',
                      _availableCrops,
                      _selectedCrops,
                      (selected) {
                        setState(() => _selectedCrops = selected);
                      },
                    ),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Cultivated Major Crops',
                  prefixIcon: Icon(
                    BootstrapIcons.tree,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _selectedCrops.isEmpty
                      ? 'Select Crops'
                      : _selectedCrops.join(', '),
                ),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: isViewOnly
                  ? null
                  : () => _showMultiSelectDialog(
                      'Select Irrigation Types',
                      _availableIrrigationTypes,
                      _selectedIrrigationTypes,
                      (selected) {
                        setState(() => _selectedIrrigationTypes = selected);
                      },
                    ),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Irrigation Types',
                  prefixIcon: Icon(
                    BootstrapIcons.water,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _selectedIrrigationTypes.isEmpty
                      ? 'Select Types'
                      : _selectedIrrigationTypes.join(', '),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 12),
            _buildSectionTitle('Financial Settings'),
            _responsiveFields([
              _buildTextField(
                _creditLimitController,
                'Credit Limit',
                isNumber: true,
                readOnly: isViewOnly,
              ),
              _buildTextField(
                _creditDaysController,
                'Credit Days',
                isNumber: true,
                readOnly: isViewOnly,
              ),
            ]),

            const SizedBox(height: 12),
            _buildSectionTitle('Additional Details'),
            _buildTextField(
              _internalNotesController,
              'Internal Notes (Optional)',
              maxLines: 2,
              readOnly: isViewOnly,
            ),

            if (profileData.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildSectionTitle('Metis Customer Record'),
              Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  _buildDetailItem('Customer Code', profileData['party_code']),
                  _buildDetailItem(
                    'Referral Code',
                    profileData['referral_code'],
                  ),
                  _buildDetailItem('Referred By', profileData['referred_by']),
                  _buildDetailItem('Source', profileData['source']),
                  _buildDetailItem('Status', profileData['status']),
                  _buildDetailItem(
                    'KYC Verified At',
                    profileData['kyc_verified_at'],
                  ),
                  _buildDetailItem(
                    'Wallet Balance',
                    profileData['wallet_balance'] == null
                        ? null
                        : '₹${profileData['wallet_balance']}',
                  ),
                  _buildDetailItem(
                    'Outstanding Balance',
                    profileData['outstanding_balance'] == null
                        ? null
                        : '₹${profileData['outstanding_balance']}',
                  ),
                  _buildDetailItem(
                    'Credit Valid Till',
                    profileData['credit_valid_till'],
                  ),
                  _buildDetailItem('Orders Count', profileData['orders_count']),
                  _buildDetailItem(
                    'First Purchase At',
                    profileData['first_purchase_at'],
                  ),
                  _buildDetailItem(
                    'Last Purchase At',
                    profileData['last_purchase_at'],
                  ),
                  _buildDetailItem(
                    'Is Blacklisted',
                    profileData['is_blacklisted'] == null
                        ? null
                        : (profileData['is_blacklisted'] == true ||
                                  profileData['is_blacklisted'] == 1
                              ? 'Yes'
                              : 'No'),
                  ),
                  _buildDetailItem('Tags', profileData['tags']),
                ],
              ),
            ],

            if (!isViewOnly && !_isEditingCustomer) ...[
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isCreating ? null : _createCustomer,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isCreating
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Create Customer',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    IconData? icon,
    bool isPhone = false,
    bool isEmail = false,
    bool isNumber = false,
    int? maxLength,
    int maxLines = 1,
    bool readOnly = false,
  }) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: isPhone
          ? TextInputType.phone
          : (isEmail
                ? TextInputType.emailAddress
                : (isNumber ? TextInputType.number : TextInputType.text)),
      maxLength: isPhone ? 10 : maxLength,
      maxLines: maxLines,
      inputFormatters: (isPhone || isNumber)
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon != null ? Icon(icon) : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        counterText: '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            if (!await _confirmDiscardCustomerEdit() || !context.mounted) {
              return;
            }
            if (widget.returnToPreviousScreen && Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          },
        ),
        title: Text(
          !_hasSearched
              ? 'Search Customer'
              : (_customers != null && _customers!.isNotEmpty)
              ? 'Customer Profile'
              : 'Create Customer',
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.dark,
        actions: [
          if (_hasSearched && !_isLoading && !_isEditingCustomer)
            IconButton(
              tooltip: 'Search another customer',
              onPressed: _startNewSearch,
              icon: const Icon(BootstrapIcons.search),
            ),
        ],
      ),
      body: WorkspaceBody(
        maxWidth: 1120,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Search Bar
              if (!_hasSearched)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enter Mobile Number',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              keyboardType: TextInputType.phone,
                              maxLength: 10,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: InputDecoration(
                                hintText: 'e.g. 9876543210',
                                prefixIcon: const Icon(BootstrapIcons.search),
                                filled: true,
                                fillColor: const Color(0xFFF9FAFC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                  borderSide: const BorderSide(
                                    color: AppTheme.border,
                                  ),
                                ),
                                counterText: '',
                              ),
                              onSubmitted: (_) => _performSearch(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: _isLoading ? null : _performSearch,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Search',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              if (!_hasSearched) const SizedBox(height: 24),

              // Results Section
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _searchError != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              BootstrapIcons.wifi_off,
                              size: 40,
                              color: Colors.blueGrey,
                            ),
                            const SizedBox(height: 12),
                            Text(_searchError!, textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _performSearch,
                              icon: const Icon(BootstrapIcons.arrow_clockwise),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : (!_hasSearched)
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              BootstrapIcons.search,
                              size: 64,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Search for a customer to begin',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      )
                    : (_customers != null && _customers!.isNotEmpty)
                    ? SingleChildScrollView(
                        child: Column(
                          children: [
                            if (_customers!.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: DropdownButtonFormField<int>(
                                  isExpanded: true,
                                  initialValue: _selectedCustomerIndex,
                                  decoration: const InputDecoration(
                                    labelText: 'Matching customers',
                                  ),
                                  items: List.generate(_customers!.length, (
                                    index,
                                  ) {
                                    final customer = _customers![index] as Map;
                                    final name =
                                        [
                                              customer['firstname'],
                                              customer['lastname'],
                                            ]
                                            .where(
                                              (value) =>
                                                  value != null &&
                                                  value
                                                      .toString()
                                                      .trim()
                                                      .isNotEmpty,
                                            )
                                            .join(' ');
                                    return DropdownMenuItem(
                                      value: index,
                                      child: Text(
                                        '${name.isEmpty ? 'Customer' : name} · ${customer['phone'] ?? 'No phone'}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }),
                                  onChanged: _isEditingCustomer
                                      ? null
                                      : (index) {
                                          if (index == null) return;
                                          setState(() {
                                            _selectedCustomerIndex = index;
                                            _clearForm();
                                            _populateForm(
                                              Map<String, dynamic>.from(
                                                _customers![index] as Map,
                                              ),
                                            );
                                          });
                                          _refreshSelectedCustomerDetails(
                                            _searchRequestId,
                                            index,
                                          );
                                        },
                                ),
                              ),
                            _buildCreateForm(isViewOnly: !_isEditingCustomer),
                          ],
                        ),
                      )
                    : SingleChildScrollView(child: _buildCreateForm()),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar:
          !_isLoading &&
              _searchError == null &&
              _customers != null &&
              _customers!.isNotEmpty
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: _customerActions(),
            )
          : null,
    );
  }

  Widget _customerActions() => LayoutBuilder(
    builder: (context, bounds) {
      final secondary = OutlinedButton.icon(
        onPressed: _isCreating
            ? null
            : _isEditingCustomer
            ? _cancelCustomerEdit
            : _startEditingCustomer,
        icon: Icon(
          _isEditingCustomer ? Icons.close : Icons.edit_outlined,
          size: 18,
        ),
        label: Text(_isEditingCustomer ? 'Cancel' : 'Edit customer'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      );
      final primary = FilledButton.icon(
        onPressed: _isCreating
            ? null
            : _isEditingCustomer
            ? _saveCustomer
            : () => _openCatalogWithCustomer(
                Map<String, dynamic>.from(
                  _customers![_selectedCustomerIndex] as Map,
                ),
              ),
        icon: _isCreating
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(
                _isEditingCustomer
                    ? Icons.check
                    : Icons.add_shopping_cart_outlined,
                size: 18,
              ),
        label: Text(_isEditingCustomer ? 'Save changes' : 'Create order'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      );
      return bounds.maxWidth < 340
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [primary, const SizedBox(height: 10), secondary],
            )
          : Row(
              children: [
                Expanded(child: secondary),
                const SizedBox(width: 12),
                Expanded(child: primary),
              ],
            );
    },
  );

  Widget _buildDetailRow(BuildContext context, String label, String value) {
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

  Widget _buildAddressCard(Map<String, dynamic> addr) {
    final village = addr['village'] is Map
        ? Map<String, dynamic>.from(addr['village'] as Map)
        : null;
    final String label = addr['label'] ?? 'Address';
    final String line1 = addr['address_line_1'] ?? '';
    final String line2 = addr['address_line_2'] ?? '';
    final String villageName = addr['village_name'] ?? '';
    final String city = addr['city'] ?? '';
    final String state = addr['state'] ?? '';
    final String pincode = addr['pincode'] ?? '';

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest
          .withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      margin: const EdgeInsets.only(bottom: 12),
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
                  label.toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 0.5,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                if (addr['is_default'] == 1 || addr['is_default'] == true) ...[
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'DEFAULT',
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const Divider(),
            if (line1.isNotEmpty) _buildDetailRow(context, 'Line 1', line1),
            if (line2.isNotEmpty) _buildDetailRow(context, 'Line 2', line2),
            if (villageName.isNotEmpty || village != null)
              _buildDetailRow(
                context,
                'Village',
                villageName.isNotEmpty
                    ? villageName
                    : village?['village_name'] ?? village?['name'] ?? '—',
              ),
            if (village != null) ...[
              _buildDetailRow(
                context,
                'Post Office',
                village['post_so_name'] ?? village['post_office'] ?? '—',
              ),
              _buildDetailRow(
                context,
                'Taluka',
                village['taluka_name'] ?? village['taluka'] ?? '—',
              ),
              _buildDetailRow(
                context,
                'District',
                village['district_name'] ?? village['district'] ?? '—',
              ),
            ],
            if (city.isNotEmpty)
              _buildDetailRow(context, 'City / District', city),
            _buildDetailRow(
              context,
              'State',
              village?['state_name'] ?? village?['state'] ?? state,
            ),
            _buildDetailRow(context, 'Pincode', village?['pincode'] ?? pincode),
          ],
        ),
      ),
    );
  }

  Widget _buildEditableAddressCard(int index) {
    final address = _editingAddresses[index];

    Widget field(String key, String label, {String? fallback}) {
      final value = address[key] ?? fallback ?? '';
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          key: ValueKey(
            'address-$index-$key-${address['id'] ?? 'new'}-${address['_village_revision'] ?? 0}',
          ),
          initialValue: value.toString(),
          decoration: InputDecoration(labelText: label),
          onChanged: (value) {
            address[key] = value;
            if (key == 'village_name') {
              address['village_id'] = null;
              address.remove('village');
            }
          },
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Address ${index + 1}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (address['id'] != null)
                  Text(
                    'Saved',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blueGrey.shade500,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            field('label', 'Address label', fallback: 'Home'),
            field('address_line_1', 'Address Line 1'),
            field('address_line_2', 'Address Line 2'),
            Autocomplete<Map<String, dynamic>>(
              optionsBuilder: (value) async {
                if (value.text.trim().length < 3) {
                  return const Iterable<Map<String, dynamic>>.empty();
                }
                return ApiService().searchVillages(value.text.trim());
              },
              displayStringForOption: (option) =>
                  '${option['village_name'] ?? option['name'] ?? ''} - ${option['pincode'] ?? ''}',
              onSelected: (option) {
                setState(() {
                  address['village'] = option;
                  address['village_id'] = option['id'];
                  address['village_name'] =
                      option['village_name'] ?? option['name'] ?? '';
                  address['city'] =
                      option['district_name'] ?? option['district'] ?? '';
                  address['state'] =
                      option['state_name'] ?? option['state'] ?? '';
                  address['pincode'] = option['pincode'] ?? '';
                  address['_village_revision'] =
                      (address['_village_revision'] as int? ?? 0) + 1;
                });
              },
              fieldViewBuilder: (context, controller, focusNode, onSubmit) {
                if (controller.text.isEmpty) {
                  final existingVillage =
                      address['village_name'] ??
                      (address['village'] is Map
                          ? address['village']['village_name'] ??
                                address['village']['name']
                          : '');
                  if (existingVillage.toString().isNotEmpty) {
                    controller.text = existingVillage.toString();
                  }
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    onSubmitted: (_) => onSubmit(),
                    onChanged: (value) {
                      address['village_name'] = value;
                      final selectedName = address['village'] is Map
                          ? address['village']['village_name'] ??
                                address['village']['name']
                          : null;
                      if (selectedName != value) {
                        address['village_id'] = null;
                        address.remove('village');
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Search Village / Pincode',
                      prefixIcon: const Icon(BootstrapIcons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                );
              },
              optionsViewBuilder: (context, onSelected, options) => Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: 250,
                      maxWidth: MediaQuery.of(context).size.width - 64,
                    ),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, optionIndex) {
                        final option = options.elementAt(optionIndex);
                        return ListTile(
                          title: Text(
                            '${option['village_name'] ?? option['name'] ?? ''} · ${option['pincode'] ?? ''}',
                          ),
                          subtitle: Text(
                            'PO: ${option['post_so_name'] ?? option['post_office'] ?? '-'} · Taluka: ${option['taluka_name'] ?? option['taluka'] ?? '-'} · District: ${option['district_name'] ?? option['district'] ?? '-'} · State: ${option['state_name'] ?? option['state'] ?? '-'}',
                          ),
                          onTap: () => onSelected(option),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: field(
                    'city',
                    'City / District',
                    fallback: address['village'] is Map
                        ? address['village']['district_name'] ??
                              address['village']['district']
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: field(
                    'state',
                    'State',
                    fallback: address['village'] is Map
                        ? address['village']['state_name'] ??
                              address['village']['state']
                        : null,
                  ),
                ),
              ],
            ),
            if (address['village'] is Map) ...[
              const SizedBox(height: 2),
              Card(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Selected Village Details',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const Divider(),
                      _buildDetailRow(
                        context,
                        'Village',
                        address['village']['village_name'] ??
                            address['village']['name'] ??
                            '—',
                      ),
                      _buildDetailRow(
                        context,
                        'Post Office',
                        address['village']['post_so_name'] ??
                            address['village']['post_office'] ??
                            '—',
                      ),
                      _buildDetailRow(
                        context,
                        'Taluka',
                        address['village']['taluka_name'] ??
                            address['village']['taluka'] ??
                            '—',
                      ),
                      _buildDetailRow(
                        context,
                        'District',
                        address['village']['district_name'] ??
                            address['village']['district'] ??
                            '—',
                      ),
                      _buildDetailRow(
                        context,
                        'State',
                        address['village']['state_name'] ??
                            address['village']['state'] ??
                            '—',
                      ),
                      _buildDetailRow(
                        context,
                        'Pincode',
                        address['village']['pincode'] ?? '—',
                      ),
                    ],
                  ),
                ),
              ),
            ],
            field(
              'pincode',
              'Pincode',
              fallback: address['village'] is Map
                  ? address['village']['pincode']
                  : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Default shipping address'),
              value:
                  address['is_default'] == true ||
                  address['is_default'] == 1 ||
                  address['is_default']?.toString() == '1',
              onChanged: (value) {
                setState(() {
                  if (value) {
                    for (final other in _editingAddresses) {
                      other['is_default'] = false;
                    }
                  }
                  address['is_default'] = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}
