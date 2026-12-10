import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';

import '../services/api_service.dart';

import 'dart:async';

class CustomerSelectionSheet extends StatefulWidget {
  final Function(Map<String, dynamic>) onSelected;
  const CustomerSelectionSheet({super.key, required this.onSelected});

  @override
  State<CustomerSelectionSheet> createState() => _CustomerSelectionSheetState();
}

class _CustomerSelectionSheetState extends State<CustomerSelectionSheet> {
  final _searchController = TextEditingController();
  List<dynamic> _customers = [];
  bool _isLoading = false;
  Timer? _debounce;
  bool _isCreating = false;
  String? _searchError;
  int _searchRequestId = 0;

  final _firstNameController = TextEditingController();
  final _middleNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _companyController = TextEditingController();
  final _gstController = TextEditingController();
  final _panController = TextEditingController();
  final _taxNoController = TextEditingController();
  final _landAreaController = TextEditingController();
  final _creditLimitController = TextEditingController();

  String _category = 'individual';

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
  void initState() {
    super.initState();
    _searchCustomers('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounce?.cancel();
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _companyController.dispose();
    _gstController.dispose();
    _panController.dispose();
    _taxNoController.dispose();
    _landAreaController.dispose();
    _creditLimitController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _searchCustomers(query);
    });
  }

  Future<void> _searchCustomers(String query) async {
    final requestId = ++_searchRequestId;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _searchError = null;
      });
    }
    try {
      final results = await ApiService().searchCustomers(query);
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _customers = results;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _customers = [];
        _isLoading = false;
        _searchError = 'Unable to search customers. Please retry.';
      });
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

    setState(() => _isLoading = true);

    Map<String, dynamic> payload = {
      'firstname': _firstNameController.text.trim(),
      'middlename': _middleNameController.text.trim(),
      'lastname': _lastNameController.text.trim(),
      'phone': phone,
      'email': _emailController.text.trim(),
      'company_name': _companyController.text.trim(),
      'gst_no': _gstController.text.trim(),
      'pan_no': _panController.text.trim(),
      'tax_no': _taxNoController.text.trim(),
      'category': _category,
      'land_area': _landAreaController.text.trim(),
      'land_unit': _selectedLandUnit ?? 'acre',
      'crops': _selectedCrops.isNotEmpty ? _selectedCrops : null,
      'irrigation_type': _selectedIrrigationTypes.isNotEmpty
          ? _selectedIrrigationTypes
          : null,
      'credit_limit': _creditLimitController.text.trim(),
      'status': 'active',
      'type': 'customer',
    };

    payload.removeWhere((key, value) => value == null || value == '');

    final newCustomer = await ApiService().createCustomer(payload);

    if (mounted) {
      setState(() => _isLoading = false);
      if (newCustomer != null) {
        widget.onSelected(newCustomer);
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to create customer')),
        );
      }
    }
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

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      height: MediaQuery.of(context).size.height * (_isCreating ? 0.85 : 0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isCreating ? 'New Customer' : 'Select Customer',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: Icon(
                  _isCreating
                      ? BootstrapIcons.x
                      : BootstrapIcons.plus_circle_fill,
                ),
                color: _isCreating
                    ? Colors.grey
                    : Theme.of(context).colorScheme.primary,
                onPressed: () {
                  setState(() {
                    _isCreating = !_isCreating;
                    if (_isCreating &&
                        _searchController.text.trim().isNotEmpty) {
                      _phoneController.text = _searchController.text.trim();
                    }
                  });
                },
              ),
            ],
          ),
          const Divider(),
          if (_isCreating) ...[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Basic Identity',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _firstNameController,
                            decoration: const InputDecoration(
                              labelText: 'First *',
                              prefixIcon: Icon(BootstrapIcons.person),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _middleNameController,
                            decoration: const InputDecoration(
                              labelText: 'Middle',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _lastNameController,
                            decoration: const InputDecoration(
                              labelText: 'Last *',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Contact Channels',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phoneController,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number *',
                        prefixIcon: Icon(BootstrapIcons.telephone),
                        counterText: '',
                      ),
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(BootstrapIcons.envelope),
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Business & Compliance',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(BootstrapIcons.briefcase),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'individual',
                          child: Text('Individual'),
                        ),
                        DropdownMenuItem(
                          value: 'business',
                          child: Text('Business'),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() => _category = val ?? 'individual');
                      },
                    ),
                    if (_category == 'business') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _companyController,
                        decoration: const InputDecoration(
                          labelText: 'Company Name',
                          prefixIcon: Icon(BootstrapIcons.building),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _gstController,
                              decoration: const InputDecoration(
                                labelText: 'GST No',
                                prefixIcon: Icon(BootstrapIcons.receipt),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _panController,
                              decoration: const InputDecoration(
                                labelText: 'PAN No',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Agriculture Profile',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _landAreaController,
                            decoration: const InputDecoration(
                              labelText: 'Land Area',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedLandUnit,
                            decoration: const InputDecoration(
                              labelText: 'Land Unit',
                              prefixIcon: Icon(BootstrapIcons.map),
                            ),
                            items: _landUnits
                                .map(
                                  (u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedLandUnit = val;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => _showMultiSelectDialog(
                        'Select Crops',
                        _availableCrops,
                        _selectedCrops,
                        (selected) {
                          setState(() => _selectedCrops = selected);
                        },
                      ),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Cultivated Major Crops',
                          prefixIcon: Icon(BootstrapIcons.tree),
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
                      onTap: () => _showMultiSelectDialog(
                        'Select Irrigation Types',
                        _availableIrrigationTypes,
                        _selectedIrrigationTypes,
                        (selected) {
                          setState(() => _selectedIrrigationTypes = selected);
                        },
                      ),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Irrigation Types',
                          prefixIcon: Icon(BootstrapIcons.water),
                        ),
                        child: Text(
                          _selectedIrrigationTypes.isEmpty
                              ? 'Select Types'
                              : _selectedIrrigationTypes.join(', '),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Financial Settings',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _creditLimitController,
                      decoration: const InputDecoration(
                        labelText: 'Credit Limit',
                        prefixIcon: Icon(BootstrapIcons.currency_rupee),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _createCustomer,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Create & Select',
                                style: TextStyle(fontSize: 16),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search by name or phone...',
                prefixIcon: const Icon(BootstrapIcons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _searchError != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_searchError!),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _searchCustomers(_searchController.text.trim()),
                            icon: const Icon(BootstrapIcons.arrow_clockwise),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  : _customers.isEmpty
                  ? const Center(child: Text('No customers found.'))
                  : ListView.separated(
                      itemCount: _customers.length,
                      separatorBuilder: (ctx, i) => const Divider(height: 1),
                      itemBuilder: (ctx, i) {
                        final c = _customers[i];
                        final name = [c['firstname'], c['lastname']]
                            .where(
                              (e) =>
                                  e != null && e.toString().trim().isNotEmpty,
                            )
                            .join(' ');
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.1),
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'C',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                          title: Text(
                            name.isNotEmpty ? name : 'Unknown',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(c['phone'] ?? 'No phone'),
                          onTap: () {
                            widget.onSelected(c);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
