import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

String _text(dynamic value, [String fallback = 'Not specified']) =>
    value == null || '$value'.trim().isEmpty ? fallback : '$value';
String _date(dynamic value) {
  final parsed = DateTime.tryParse('$value')?.toLocal();
  if (parsed == null) return 'Not recorded';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${parsed.day} ${months[parsed.month - 1]} ${parsed.year} · ${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
}

String _number(dynamic value) {
  final number = num.tryParse('$value');
  return number == null || !number.isFinite ? '—' : number.toStringAsFixed(2);
}

class FieldOperationsHeader extends StatelessWidget {
  const FieldOperationsHeader({
    super.key,
    required this.trips,
    required this.total,
    required this.loading,
    required this.canUseTrips,
    required this.onTripAction,
    required this.onRetryActive,
    this.activeTripId,
    this.checkingActive = false,
    this.activeError,
  });
  final List<Map<String, dynamic>> trips;
  final int total;
  final bool loading;
  final bool canUseTrips;
  final VoidCallback onTripAction;
  final VoidCallback onRetryActive;
  final String? activeTripId;
  final bool checkingActive;
  final String? activeError;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF302454), Color(0xFF6550AF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.explore_outlined, color: Color(0xFFD8CCFF), size: 18),
            SizedBox(width: 8),
            Text(
              'FIELD WORKSPACE',
              style: TextStyle(
                color: Color(0xFFD8CCFF),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Every journey.\nA clearer picture.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -.7,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Trips, customer visits and approvals across your authorized team.',
          style: TextStyle(color: Color(0xFFE1D9F4), height: 1.5),
        ),
        if (canUseTrips) ...[
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: checkingActive || activeError != null
                ? null
                : onTripAction,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Color(0xFF49337D),
            ),
            icon: Icon(
              activeTripId == null
                  ? Icons.add_rounded
                  : Icons.stop_circle_outlined,
            ),
            label: Text(
              checkingActive
                  ? 'Checking trip…'
                  : activeError != null
                  ? 'Trip status unavailable'
                  : activeTripId == null
                  ? 'Start trip'
                  : 'End trip',
            ),
          ),
        ],
        if (canUseTrips && activeTripId != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Trip #$activeTripId is running. End this trip before starting another.',
              style: const TextStyle(color: Color(0xFFE1D9F4)),
            ),
          ),
        if (canUseTrips && activeError != null) ...[
          const SizedBox(height: 10),
          Text(activeError!, style: const TextStyle(color: Colors.white)),
          TextButton(
            onPressed: checkingActive ? null : onRetryActive,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Retry trip status'),
          ),
        ],
        const SizedBox(height: 22),
        const Divider(color: Color(0xFF8978B7)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 12,
            runSpacing: 18,
            children: [
              for (final stat in [
                (loading ? '—' : '$total', 'Matching trips'),
                (
                  loading
                      ? '—'
                      : '${trips.where((t) => t['status'] == 'active').length}',
                  'In progress · page',
                ),
                (
                  loading
                      ? '—'
                      : '${trips.where((t) => t['approval_status'] == 'pending').length}',
                  'To review · page',
                ),
              ])
                SizedBox(
                  width: box.maxWidth < 400
                      ? (box.maxWidth - 12) / 2
                      : (box.maxWidth - 24) / 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stat.$1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        stat.$2,
                        style: const TextStyle(
                          color: Color(0xFFE1D9F4),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class FieldOperationsEmpty extends StatelessWidget {
  const FieldOperationsEmpty({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.primary, size: 36),
          const SizedBox(height: 14),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    ),
  );
}

/// Register-only presentation. Actions and authorization remain in the trip screen.
class FieldTripCard extends StatelessWidget {
  const FieldTripCard({super.key, required this.trip, required this.onOpen});
  final Map<String, dynamic> trip;
  final VoidCallback onOpen;

  Widget badge(String label, Color color, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withAlpha(18),
      border: Border.all(color: color.withAlpha(30)),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget detail(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    String? secondary,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppTheme.light,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: AppTheme.secondary),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 3),
            Text(value, style: Theme.of(context).textTheme.titleSmall),
            if (secondary != null) ...[
              const SizedBox(height: 3),
              Text(secondary, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final employee = trip['employee'] as Map? ?? {};
    final manager = employee['manager'] as Map? ?? {};
    final reviewer = trip['reviewer'] as Map? ?? {};
    final visits = (trip['visits'] as List? ?? []).whereType<Map>().toList();
    final visited = visits.where((v) => v['status'] == 'visited').length;
    final active = trip['status'] == 'active';
    final approval = _text(trip['approval_status'], 'draft');
    final approvalLabel = switch (approval) {
      'pending' => 'Pending review',
      'approved' => 'Approved',
      'rejected' => 'Rejected',
      'draft' => 'Not submitted',
      _ => approval.replaceAll('_', ' '),
    };
    final approvalColor = switch (approval) {
      'approved' => AppTheme.success,
      'rejected' => AppTheme.danger,
      'pending' => AppTheme.warning,
      _ => AppTheme.secondary,
    };
    final start = num.tryParse('${trip['start_odometer_km']}');
    final end = num.tryParse('${trip['end_odometer_km']}');
    final distance = start != null && end != null
        ? '${_number(end - start)} km'
        : 'Not available';
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withAlpha(18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.route_outlined,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TRIP #${trip['id']}',
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          letterSpacing: .8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _text(employee['name'], 'Employee'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (employee['employee_id'] != null)
                        Text(
                          '${employee['employee_id']}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onOpen,
                  tooltip: 'Open trip #${trip['id']}',
                  icon: const Icon(Icons.arrow_outward_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                badge(
                  active
                      ? 'In progress'
                      : _text(trip['status'], 'Unknown') == 'completed'
                      ? 'Ended'
                      : _text(trip['status'], 'Unknown'),
                  active ? AppTheme.success : AppTheme.secondary,
                  active ? Icons.near_me_outlined : Icons.flag_outlined,
                ),
                badge(
                  approvalLabel,
                  approvalColor,
                  approval == 'approved'
                      ? Icons.verified_outlined
                      : Icons.fact_check_outlined,
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1),
            ),
            LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth >= 650
                    ? (box.maxWidth - 20) / 2
                    : box.maxWidth;
                return Wrap(
                  spacing: 20,
                  runSpacing: 20,
                  children: [
                    SizedBox(
                      width: width,
                      child: detail(
                        context,
                        Icons.play_circle_outline,
                        'Started',
                        _date(trip['started_at']),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: detail(
                        context,
                        Icons.flag_outlined,
                        'Ended',
                        trip['ended_at'] == null
                            ? active
                                  ? 'In progress'
                                  : 'Not recorded'
                            : _date(trip['ended_at']),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: detail(
                        context,
                        Icons.work_outline,
                        'Trip purpose',
                        _text(trip['purpose']),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: detail(
                        context,
                        Icons.directions_car_outlined,
                        'Vehicle',
                        _text(trip['vehicle_type_name']),
                        secondary: _text(
                          trip['vehicle_registration'],
                          'Registration not specified',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: detail(
                        context,
                        Icons.speed_outlined,
                        'Odometer distance',
                        distance,
                        secondary:
                            'Start ${_number(trip['start_odometer_km'])} km  →  End ${_number(trip['end_odometer_km'])} km',
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: detail(
                        context,
                        Icons.supervisor_account_outlined,
                        'Reporting manager',
                        _text(manager['name'], 'Not assigned'),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.light,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.people_outline,
                        size: 18,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Customers & businesses',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        '$visited/${visits.length} visited',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (visits.isEmpty) const Text('No customers assigned.'),
                  for (final visit in visits.take(3)) _visit(context, visit),
                  if (visits.length > 3)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: EdgeInsets.zero,
                      title: Text(
                        'Show ${visits.length - 3} more customers',
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12,
                        ),
                      ),
                      children: [
                        for (final visit in visits.skip(3))
                          _visit(context, visit),
                      ],
                    ),
                ],
              ),
            ),
            if (reviewer['name'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  'Reviewer: ${reviewer['name']}${trip['reviewed_at'] == null ? '' : ' · ${_date(trip['reviewed_at'])}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (_text(trip['notes'], '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text('Notes: ${trip['notes']}'),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _evidence(
                  Icons.location_on_outlined,
                  '${trip['logs_count'] ?? 0} location & device logs',
                ),
                _evidence(
                  Icons.photo_library_outlined,
                  '${trip['photos_count'] ?? 0} photos',
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('View trip & live map'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _evidence(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppTheme.secondary),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          style: const TextStyle(color: AppTheme.secondary, fontSize: 12),
        ),
      ),
    ],
  );

  Widget _visit(BuildContext context, Map visit) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            visit['status'] == 'visited'
                ? Icons.check_circle_outline
                : Icons.radio_button_unchecked,
            size: 15,
            color: visit['status'] == 'visited'
                ? AppTheme.success
                : AppTheme.secondary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_text(visit['business_name'], '').isNotEmpty)
                Text(
                  '${visit['business_name']}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              Text(_text(visit['customer_name'], 'Customer')),
              Text(
                _text(visit['status'], 'planned').replaceAll('_', ' '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
