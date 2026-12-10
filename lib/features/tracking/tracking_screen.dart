import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:uuid/uuid.dart';

import 'start_trip_screen.dart';
import 'field_operations_layout.dart';
import 'trip_route_map.dart';
import 'trip_overview_layout.dart';
import 'tracking_service.dart';
import 'tracking_store.dart';
import 'trip_logs_screen.dart';
import 'trip_photo_upload_screen.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key, this.apiService});
  final ApiService? apiService;
  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen>
    with WidgetsBindingObserver {
  late final api = widget.apiService ?? ApiService();
  final search = TextEditingController();
  Timer? debounce;
  List<Map<String, dynamic>> trips = [];
  bool loading = true;
  String? error;
  String filter = 'All';
  String approval = 'All';
  String period = 'All dates';
  int dateRevision = 0;
  DateTimeRange? dates;
  int page = 1;
  int lastPage = 1;
  int total = 0;
  int generation = 0;
  int activeGeneration = 0;
  String? activeTripId;
  bool checkingActive = true;
  bool tripActionBusy = false;
  String? activeError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refreshActiveTrip());
  }

  Future<String?> checkActiveTrip() async {
    if (!context.read<AuthProvider>().can('trips-use')) {
      if (mounted) setState(() => checkingActive = false);
      return null;
    }
    final request = ++activeGeneration;
    setState(() {
      checkingActive = true;
      activeError = null;
    });
    try {
      final id = await api.getActiveTripId();
      if (request != activeGeneration) {
        throw StateError('Trip check superseded');
      }
      if (mounted && request == activeGeneration) {
        setState(() {
          activeTripId = id;
          checkingActive = false;
        });
      }
      return id;
    } catch (_) {
      if (mounted && request == activeGeneration) {
        setState(() {
          checkingActive = false;
          activeError = 'Could not check your running trip. Retry before starting a trip.';
        });
      }
      rethrow;
    }
  }

  Future<void> refreshActiveTrip() async {
    try {
      await checkActiveTrip();
    } catch (_) {
      /* Retry is shown separately from the register. */
    }
  }

  Future<void> handleTripAction() async {
    if (tripActionBusy || !context.read<AuthProvider>().can('trips-use')) {
      return;
    }
    setState(() => tripActionBusy = true);
    try {
      final id = await checkActiveTrip();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => id == null
              ? StartTripScreen(apiService: api)
              : TripDetailScreen(id: id, apiService: api, openEndTrip: true),
        ),
      );
      if (mounted) await load();
    } catch (_) {
      // The active-state error and retry control remain visible in the header.
    } finally {
      if (mounted) setState(() => tripActionBusy = false);
    }
  }

  String dateParam(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    debounce?.cancel();
    unawaited(refreshActiveTrip());
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await api.getTrips(
        page: page,
        status: filter == 'All' ? null : filter,
        approvalStatus: approval == 'All' ? null : approval,
        search: search.text.trim().isEmpty ? null : search.text.trim(),
        from: dates == null ? null : dateParam(dates!.start),
        to: dates == null ? null : dateParam(dates!.end),
      );
      if (!mounted || request != generation) return;
      setState(() {
        trips = (result['data'] as List)
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        lastPage = (result['last_page'] as num?)?.toInt() ?? 1;
        total = (result['total'] as num?)?.toInt() ?? trips.length;
      });
    } catch (_) {
      if (mounted && request == generation) {
        setState(
          () => error = 'Unable to load trips. Check your connection and access permissions.',
        );
      }
    } finally {
      if (mounted && request == generation) setState(() => loading = false);
    }
  }

  void apply() {
    page = 1;
    load();
  }

  Future<void> changePeriod(String value) async {
    DateTimeRange? range;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (value == 'Custom range') {
      range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: today,
        initialDateRange: dates,
      );
      if (!mounted) return;
      if (range == null) {
        setState(() => dateRevision++);
        return;
      }
    } else if (value != 'All dates') {
      final start = switch (value) {
        'Yesterday' => today.subtract(const Duration(days: 1)),
        'This week' => today.subtract(Duration(days: today.weekday - 1)),
        'This month' => DateTime(now.year, now.month),
        _ => today,
      };
      range = DateTimeRange(
        start: start,
        end: value == 'Yesterday' ? start : today,
      );
    }
    setState(() {
      period = value;
      dates = range;
    });
    apply();
  }

  Future<void> openTrip(Map<String, dynamic> trip) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => TripDetailScreen(id: '${trip['id']}'),
      ),
    );
    if (mounted) load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Field operations'),
      actions: [
        IconButton(
          onPressed: loading ? null : load,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh trips',
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: load,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
            ),
            children: [
              FieldOperationsHeader(
                trips: trips,
                total: total,
                loading: loading || error != null,
                canUseTrips: context.watch<AuthProvider>().can('trips-use'),
                activeTripId: activeTripId,
                checkingActive: checkingActive || tripActionBusy,
                activeError: activeError,
                onRetryActive: refreshActiveTrip,
                onTripAction: handleTripAction,
              ),
              const SizedBox(height: 20),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Trip register',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                search.clear();
                                filter = 'All';
                                approval = 'All';
                                period = 'All dates';
                                dates = null;
                              });
                              apply();
                            },
                            icon: const Icon(Icons.restart_alt, size: 17),
                            label: const Text('Reset'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: search,
                        maxLength: 100,
                        decoration: InputDecoration(
                          counterText: '',
                          prefixIcon: const Icon(Icons.search),
                          hintText: 'Employee, purpose, customer or vehicle',
                          suffixIcon: search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    search.clear();
                                    apply();
                                  },
                                ),
                        ),
                        onSubmitted: (_) => apply(),
                        onChanged: (_) {
                          // Invalidate an in-flight response immediately when filters change.
                          generation++;
                          setState(() => loading = true);
                          debounce?.cancel();
                          debounce = Timer(
                            const Duration(milliseconds: 400),
                            apply,
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, box) {
                          final width = box.maxWidth >= 700
                              ? (box.maxWidth - 24) / 3
                              : box.maxWidth;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: width,
                                child: DropdownButtonFormField<String>(
                                  key: ValueKey('status-$filter'),
                                  initialValue: filter,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Trip status',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'All',
                                      child: Text('All trips'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'active',
                                      child: Text('In progress'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'completed',
                                      child: Text('Ended'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => filter = v);
                                      apply();
                                    }
                                  },
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: DropdownButtonFormField<String>(
                                  key: ValueKey('approval-$approval'),
                                  initialValue: approval,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Approval',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'All',
                                      child: Text('All approvals'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'draft',
                                      child: Text('Not submitted'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'pending',
                                      child: Text('Pending review'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'approved',
                                      child: Text('Approved'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'rejected',
                                      child: Text('Rejected'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => approval = v);
                                      apply();
                                    }
                                  },
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: DropdownButtonFormField<String>(
                                  key: ValueKey('$period-$dateRevision'),
                                  initialValue: period,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Date range',
                                  ),
                                  items:
                                      [
                                            'All dates',
                                            'Today',
                                            'Yesterday',
                                            'This week',
                                            'This month',
                                            'Custom range',
                                          ]
                                          .map(
                                            (v) => DropdownMenuItem(
                                              value: v,
                                              child: Text(v),
                                            ),
                                          )
                                          .toList(),
                                  onChanged: (v) {
                                    if (v != null) changePeriod(v);
                                  },
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (dates != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            '${dateParam(dates!.start)} — ${dateParam(dates!.end)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (error != null)
                FieldOperationsEmpty(
                  icon: Icons.cloud_off_outlined,
                  title: 'Trips could not be loaded',
                  message: error!,
                  action: TextButton(
                    onPressed: load,
                    child: const Text('Retry'),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '$total trips · Page $page of $lastPage',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (trips.isEmpty)
                  const FieldOperationsEmpty(
                    icon: Icons.route_outlined,
                    title: 'No matching trips',
                    message: 'Try another search, status or date range.',
                  ),
                for (final trip in trips)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: FieldTripCard(
                      trip: trip,
                      onOpen: () => openTrip(trip),
                    ),
                  ),
                if (lastPage > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: page > 1
                            ? () {
                                page--;
                                load();
                              }
                            : null,
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Previous'),
                      ),
                      Text('$page / $lastPage'),
                      OutlinedButton.icon(
                        onPressed: page < lastPage
                            ? () {
                                page++;
                                load();
                              }
                            : null,
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Next'),
                      ),
                    ],
                  ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ),
  );
}

class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({
    super.key,
    required this.id,
    this.apiService,
    this.openEndTrip = false,
  });
  final String id;
  final ApiService? apiService;
  final bool openEndTrip;
  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late final api = widget.apiService ?? ApiService();
  bool endPromptOpened = false;
  Map<String, dynamic>? result;
  String? error;
  bool busy = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!busy) load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final data = await api.getTrip(widget.id);
      if (mounted) {
        setState(() {
          result = data;
          error = null;
        });
        final trip = data['data'] as Map?;
        final auth = context.read<AuthProvider>();
        if (widget.openEndTrip &&
            !endPromptOpened &&
            trip?['status'] == 'active' &&
            '${trip?['user_id']}' == '${auth.user?['id']}' &&
            auth.can('trips-use')) {
          endPromptOpened = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !busy) endTrip();
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not refresh trip. Displayed information may be outdated.',
        );
      }
    }
  }

  Future<void> action(String action, Map<String, dynamic> data) async {
    if (busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Confirm $action'),
        content: const Text('This updates the trip on the server.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      if (action == 'end' && trackingSupported) {
        final owner = context.read<AuthProvider>().user!['id'].toString();
        await TrackingStore().start(owner, widget.id);
        await TripTracking.end(owner, widget.id, data);
      } else {
        await api.tripAction(widget.id, action, data);
      }
      await load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Update rejected. Refresh the trip and check required evidence or permissions.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> endTrip() async {
    final controller = TextEditingController();
    final key = GlobalKey<FormState>();
    final reading = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('End trip'),
        content: Form(
          key: key,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Closing odometer (km)',
              helperText: 'Optional',
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return null;
              final number = double.tryParse(value);
              final start =
                  double.tryParse('${result?['data']['start_odometer_km']}') ??
                  0;
              if (number == null ||
                  !number.isFinite ||
                  number < start ||
                  number > 9999999999 ||
                  !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) {
                return 'Enter a valid reading at least $start';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(c, controller.text.trim());
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(seconds: 1), controller.dispose);
    if (reading != null && mounted) {
      await action('end', {
        'ended_at': DateTime.now().toUtc().toIso8601String(),
        if (reading.isNotEmpty) 'end_odometer_km': reading,
      });
    }
  }

  Future<void> captureLocation() async {
    setState(() => busy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Enable device location services.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError(
          'Location permission is required. Enable it in device settings.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      final owner = context.read<AuthProvider>().user!['id'].toString();
      await TrackingStore().start(owner, widget.id);
      await TrackingStore().append(owner, widget.id, {
        'client_id': const Uuid().v4(),
        'recorded_at': position.timestamp.toUtc().toIso8601String(),
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy_m': position.accuracy,
        'event': 'location',
        'gps_enabled': true,
        'is_mock_location': position.isMocked,
      });
      await TripTracking.resume();
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Location was not uploaded. $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> review(String decision) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$decision trip'),
        content: TextField(
          controller: controller,
          maxLength: 3000,
          decoration: const InputDecoration(
            labelText: 'Review note',
            helperText: 'Required for rejection',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (decision != 'rejected' || controller.text.trim().isNotEmpty) {
                Navigator.pop(c, controller.text.trim());
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    // Dialog transition retains the text field briefly; defer controller disposal.
    Future.delayed(const Duration(seconds: 1), controller.dispose);
    if (note != null && mounted) {
      await action('review', {
        'decision': decision,
        'note': note,
        'approval_version': result!['data']['approval_version'],
      });
    }
  }

  Future<void> editVisit(Map visit) async {
    final notes = TextEditingController(text: '${visit['notes'] ?? ''}');
    String status = ['planned', 'visited', 'skipped'].contains(visit['status'])
        ? '${visit['status']}'
        : 'planned';
    final update = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Update customer visit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Visit status'),
                items: const [
                  DropdownMenuItem(value: 'planned', child: Text('Planned')),
                  DropdownMenuItem(value: 'visited', child: Text('Visited')),
                  DropdownMenuItem(value: 'skipped', child: Text('Skipped')),
                ],
                onChanged: (v) => status = v!,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: notes,
                maxLength: 3000,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Visit notes',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, {
              'status': status,
              'notes': notes.text.trim(),
            }),
            child: const Text('Save visit'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), notes.dispose);
    if (update == null || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await api.updateTripVisit(widget.id, '${visit['id']}', update);
      await load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Visit update was rejected. Refresh the trip and check whether evidence is locked.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _tripEvidence(Map trip, Map summary) => Card(
    margin: EdgeInsets.zero,
    child: Column(
      children: [
        ListTile(
          leading: const Icon(Icons.timeline),
          title: const Text('Location & device logs'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => TripLogsScreen(trip: widget.id),
            ),
          ),
        ),
        ExpansionTile(
          title: Text('Photos (${(trip['photos'] as List? ?? []).length})'),
          children: [
            for (final photo in (trip['photos'] as List? ?? []))
              TripPhotoTile(trip: widget.id, photo: photo),
          ],
        ),
        ExpansionTile(
          title: const Text('Route quality & statistics'),
          children: [
            ListTile(
              title: const Text('GPS distance'),
              trailing: Text('${summary['gps_distance_km'] ?? 0} km'),
            ),
            ListTile(
              title: const Text('Duration'),
              trailing: Text('${summary['duration_seconds'] ?? 0} seconds'),
            ),
            ListTile(
              title: const Text('Route gaps'),
              trailing: Text('${summary['route_gaps'] ?? 0}'),
            ),
            ListTile(
              title: const Text('Excluded GPS samples'),
              trailing: Text('${summary['excluded_logs'] ?? 0}'),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Additional trip information'),
          children: [
            for (final entry in trip.entries.where(
              (e) => e.value != null && e.value is! List && e.value is! Map,
            ))
              ListTile(
                title: Text(entry.key.toString().replaceAll('_', ' ')),
                subtitle: Text('${entry.value}'),
              ),
            for (final entry
                in ((trip['employee'] as Map?) ?? {}).entries.where(
                  (e) => e.value != null && e.value is! Map && e.value is! List,
                ))
              ListTile(
                title: Text(
                  'Employee ${entry.key.toString().replaceAll('_', ' ')}',
                ),
                subtitle: Text('${entry.value}'),
              ),
          ],
        ),
        ExpansionTile(
          title: const Text('Review history'),
          children: [
            for (final review in (trip['reviews'] as List? ?? []))
              ListTile(
                title: Text(
                  '${review['action']} • ${review['actor']?['name'] ?? ''}',
                ),
                subtitle: Text(
                  '${review['note'] ?? ''}\n${review['created_at'] ?? ''}',
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _localTrackingStatus(Map trip) {
    final owner = context.read<AuthProvider>().user!['id'].toString();
    return FutureBuilder<List<Map<String, Object?>>>(
      future: TrackingStore().journeys(owner),
      builder: (context, snapshot) {
        final local = snapshot.data
            ?.where((j) => j['trip'] == widget.id)
            .firstOrNull;
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  local?['ending'] != null
                      ? 'Trip stopped locally • waiting for sync'
                      : local?['capturing'] == 1
                      ? 'Trip recording requested on this device'
                      : 'This device is not recording this trip',
                ),
                if (local?['capturing'] == 1)
                  FutureBuilder<Map<String, bool>>(
                    future: TripTracking.health(),
                    builder: (_, health) {
                      if (health.hasError) {
                        return const Text(
                          'Unable to check the recording service. Resume tracking and check app settings.',
                        );
                      }
                      final status = health.data;
                      if (status == null) {
                        return const Text('Checking recording service…');
                      }
                      return Text(
                        status['running'] != true
                            ? 'Recording service is not running. Tap Resume tracking.'
                            : status['gps'] != true
                            ? 'GPS is disabled. Enable device location to collect positions.'
                            : status['background'] != true
                            ? 'Background location permission is missing. Allow location all the time in app settings.'
                            : 'Background service running • GPS enabled',
                      );
                    },
                  ),
                if (local?['error'] != null) Text('${local!['error']}'),
                if (local?['sync_error'] != null)
                  Text('${local!['sync_error']}'),
                if (local?['last_location'] != null)
                  Text('Last saved GPS sample: ${local!['last_location']}'),
                if (local != null)
                  FutureBuilder<int>(
                    future: TrackingStore().pending(owner, widget.id),
                    builder: (_, count) => Text(
                      '${count.data ?? 0} logs waiting to sync • batches up to 50',
                    ),
                  ),
                FutureBuilder<int>(
                  future: TrackingStore().syncedToday(owner, widget.id),
                  builder: (_, count) => Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const LogSyncBadge(synced: true),
                        Text('${count.data ?? 0} logs confirmed today'),
                      ],
                    ),
                  ),
                ),
                if (trip['status'] == 'active' && local?['ending'] == null)
                  TextButton(
                    onPressed: () async {
                      try {
                        await TripTracking.start(
                          owner,
                          widget.id,
                          startedAt: DateTime.tryParse('${trip['started_at']}'),
                        );
                        if (mounted) setState(() {});
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text('$e')));
                        }
                      }
                    },
                    child: const Text('Resume tracking on this device'),
                  ),
                const Text(
                  'Keep location permission enabled. Force stop, power off, or revoked permissions can interrupt recording.',
                ),
                TextButton(
                  onPressed: Geolocator.openAppSettings,
                  child: const Text('App location settings'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = result?['data'] as Map?;
    final summary = result?['summary'] as Map?;
    final own =
        trip != null &&
        '${trip['user_id']}' == '${context.watch<AuthProvider>().user?['id']}';
    final canWrite = own && context.read<AuthProvider>().can('trips-use');
    final editable =
        canWrite && !['pending', 'approved'].contains(trip['approval_status']);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip overview'),
        actions: [
          IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh trip',
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: ListView(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
            ),
            children: [
              if (error != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline),
                        const SizedBox(width: 12),
                        Expanded(child: Text(error!)),
                        TextButton(onPressed: load, child: const Text('Retry')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (trip == null && error == null)
                const Center(child: CircularProgressIndicator()),
              if (busy) const LinearProgressIndicator(),
              if (trip != null) ...[
                TripOverviewLayout(
                  id: widget.id,
                  onVisit: editable && !busy ? editVisit : null,
                  trip: trip,
                  summary: summary ?? {},
                  map: TripRouteMap(tripId: widget.id, summary: summary ?? {}),
                  evidence: _tripEvidence(trip, summary ?? {}),
                  deviceStatus: own && trackingSupported
                      ? _localTrackingStatus(trip)
                      : null,
                  actions: [
                    if (editable)
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                final uploaded = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TripPhotoUploadScreen(
                                      trip: widget.id,
                                      api: api,
                                    ),
                                  ),
                                );
                                if (uploaded == true && mounted) load();
                              },
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Add evidence'),
                      ),
                    if (canWrite && trip['status'] == 'active')
                      OutlinedButton.icon(
                        onPressed: busy ? null : captureLocation,
                        icon: const Icon(Icons.my_location),
                        label: const Text('Record current location'),
                      ),
                    if (canWrite && trip['status'] == 'active')
                      FilledButton(
                        onPressed: busy ? null : endTrip,
                        child: const Text('End trip'),
                      ),
                    if (canWrite &&
                        trip['status'] == 'completed' &&
                        ['draft', 'rejected'].contains(trip['approval_status']))
                      FilledButton(
                        onPressed: busy ? null : () => action('submit', {}),
                        child: const Text('Submit for review'),
                      ),
                    if (trip['can_review'] == true &&
                        trip['approval_status'] == 'pending')
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          FilledButton(
                            onPressed: busy ? null : () => review('approved'),
                            child: const Text('Approve'),
                          ),
                          OutlinedButton(
                            onPressed: busy ? null : () => review('rejected'),
                            child: const Text('Reject'),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
