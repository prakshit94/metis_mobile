import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../services/api_service.dart';
import 'tracking_service.dart';
import 'trip_customer_picker.dart';

import 'package:shared_preferences/shared_preferences.dart';

class StartTripScreen extends StatefulWidget {
  const StartTripScreen({super.key, this.apiService});
  final ApiService? apiService;
  @override
  State<StartTripScreen> createState() => _StartTripScreenState();
}

class _StartTripScreenState extends State<StartTripScreen> {
  final form = GlobalKey<FormState>();
  final odometer = TextEditingController();
  late final ApiService api = widget.apiService ?? ApiService();
  List<Map<String, dynamic>> options = [];
  String? purposeId;
  String? vehicleTypeId;
  Map<String, Map> customers = {};
  bool loadingOptions = true;
  String? optionsError;

  @override
  void initState() {
    super.initState();
    loadOptions();
  }

  Future<void> loadOptions() async {
    setState(() {
      loadingOptions = true;
      optionsError = null;
    });
    try {
      final records = await api.getTripOptions();
      if (!mounted) return;
      setState(() {
        options = records;
        if (!records.any(
          (o) => o['kind'] == 'purpose' && '${o['id']}' == purposeId,
        )) {
          purposeId = null;
        }
        if (!records.any(
          (o) => o['kind'] == 'vehicle' && '${o['id']}' == vehicleTypeId,
        )) {
          vehicleTypeId = null;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => optionsError =
              'Could not load trip options. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => loadingOptions = false);
    }
  }

  Widget optionDropdown(
    String kind,
    String label,
    String? selected,
    ValueChanged<String?> changed,
  ) {
    final records = options.where((o) => o['kind'] == kind).toList();
    return DropdownButtonFormField<String>(
      key: ValueKey(
        '$kind-$loadingOptions-$selected-${records.map((o) => o['id']).join(',')}',
      ),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        helperText: !loadingOptions && optionsError == null && records.isEmpty
            ? 'No active options. Ask your administrator to configure them.'
            : null,
        helperMaxLines: 3,
      ),
      items: records
          .map(
            (o) => DropdownMenuItem(
              value: '${o['id']}',
              child: Text('${o['name']}', overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: busy || loadingOptions || optionsError != null
          ? null
          : changed,
      validator: (value) => value == null ? 'Select $label' : null,
    );
  }

  final vehicle = TextEditingController();
  final clientId = const Uuid().v4();
  PlatformFile? photo;
  Uint8List? photoBytes;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    odometer.dispose();
    vehicle.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (!mounted || files.isEmpty) return;
      final file = files.single;
      if ((await file.length() ?? 10485761) > 10 * 1024 * 1024) {
        setState(() => error = 'Select a readable image up to 10 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        photoBytes = bytes;
        photo = file;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not open photo picker. Please retry.');
      }
    }
  }

  Future<void> save() async {
    if (busy ||
        loadingOptions ||
        optionsError != null ||
        !form.currentState!.validate()) {
      return;
    }
    if (photo == null) {
      setState(() => error = 'Starting odometer photo is required.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    bool created = false;
    try {
      await TripTracking.requirePermission();
      final prefs = await SharedPreferences.getInstance();
      final owner = prefs.getString('session_user_id');
      if (owner == null) {
        throw StateError('Sign in again before starting a trip.');
      }
      final trip = await api.startTrip(
        {
          'client_id': clientId,
          'started_at': DateTime.now().toUtc().toIso8601String(),
          'start_odometer_km': odometer.text.trim(),
          'purpose_id': purposeId,
          'vehicle_type_id': vehicleTypeId,
          if (customers.isNotEmpty)
            'customer_ids': customers.keys.map(int.parse).toList(),
          'vehicle_registration': vehicle.text.trim(),
        },
        photoBytes!,
        photo!.name,
      );
      created = true;
      await TripTracking.start(
        owner,
        trip['id'].toString(),
        startedAt: DateTime.tryParse('${trip['started_at']}'),
      );
      if (mounted) Navigator.pop(context);
    } catch (failure) {
      if (mounted) {
        setState(
          () => error = created
              ? 'Trip created, but background recording could not start. Open the trip overview and resume tracking after checking location permissions.'
              : failure is StateError
              ? failure.message
              : 'Could not start trip. Check location access, your connection, photo, and any existing active trip.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Start a trip')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Ready for the field',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Record your starting reading and attach its photo. This trip records location in the background until you stop it. Allow location access, including background access for recovery after restart. Samples are saved on this device before upload.',
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: odometer,
                enabled: !busy,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Starting odometer (km)',
                ),
                validator: (v) {
                  final n = double.tryParse(v ?? '');
                  return n == null ||
                          !n.isFinite ||
                          n < 0 ||
                          n > 9999999999 ||
                          !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(v!)
                      ? 'Enter a valid reading with up to 2 decimal places'
                      : null;
                },
              ),
              const SizedBox(height: 16),
              if (loadingOptions) const LinearProgressIndicator(),
              if (optionsError != null) ...[
                Text(
                  optionsError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                TextButton.icon(
                  onPressed: loadOptions,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry options'),
                ),
              ],
              optionDropdown(
                'purpose',
                'Trip purpose',
                purposeId,
                (value) => setState(() => purposeId = value),
              ),
              const SizedBox(height: 16),
              optionDropdown(
                'vehicle',
                'Vehicle type',
                vehicleTypeId,
                (value) => setState(() => vehicleTypeId = value),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: vehicle,
                enabled: !busy,
                maxLength: 30,
                decoration: const InputDecoration(
                  labelText: 'Vehicle registration',
                ),
              ),
              const SizedBox(height: 16),
              if (api.canSelectTripCustomers) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Planned customer visits',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (customers.isEmpty)
                          const Text(
                            'Optionally link customers or businesses to this trip.',
                          ),
                        for (final customer in customers.values)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(tripCustomerName(customer)),
                            trailing: IconButton(
                              tooltip: 'Remove customer',
                              onPressed: busy
                                  ? null
                                  : () => setState(
                                      () =>
                                          customers.remove('${customer['id']}'),
                                    ),
                              icon: const Icon(Icons.close),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  final selected =
                                      await Navigator.push<Map<String, Map>>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => TripCustomerPicker(
                                            api: api,
                                            selected: customers,
                                          ),
                                        ),
                                      );
                                  if (selected != null && mounted) {
                                    setState(() => customers = selected);
                                  }
                                },
                          icon: const Icon(Icons.people_outline),
                          label: Text(
                            customers.isEmpty
                                ? 'Select customers'
                                : 'Change selection',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              OutlinedButton.icon(
                onPressed: busy ? null : pick,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(photo?.name ?? 'Attach starting odometer photo'),
              ),
              if (photoBytes != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Image.memory(
                    photoBytes!,
                    height: 180,
                    errorBuilder: (_, e, stack) =>
                        const Text('Image preview unavailable'),
                  ),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: busy ? null : Geolocator.openAppSettings,
                icon: const Icon(Icons.location_on_outlined),
                label: const Text('Background location settings'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed:
                    busy ||
                        loadingOptions ||
                        optionsError != null ||
                        !options.any((o) => o['kind'] == 'purpose') ||
                        !options.any((o) => o['kind'] == 'vehicle')
                    ? null
                    : save,
                child: Text(busy ? 'Starting…' : 'Start trip'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
