import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Presentation-only layout; trip actions and permissions remain in the screen.
class TripOverviewLayout extends StatelessWidget {
  const TripOverviewLayout({
    super.key,
    required this.id,
    required this.trip,
    required this.summary,
    required this.map,
    required this.evidence,
    required this.actions,
    this.deviceStatus,
    this.onVisit,
  });
  final String id;
  final Map trip;
  final Map summary;
  final Widget map;
  final Widget evidence;
  final List<Widget> actions;
  final Widget? deviceStatus;
  final ValueChanged<Map>? onVisit;

  String value(dynamic v, [String fallback = 'Not available']) =>
      v == null || '$v'.trim().isEmpty ? fallback : '$v';
  String title(dynamic v) {
    final text = value(v, 'Unknown').replaceAll('_', ' ');
    return text[0].toUpperCase() + text.substring(1);
  }

  String date(dynamic v) {
    final parsed = DateTime.tryParse('$v')?.toLocal();
    if (parsed == null) return value(v);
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

  String get duration {
    final seconds = num.tryParse('${summary['duration_seconds']}')?.toInt();
    if (seconds == null) return '—';
    final d = Duration(seconds: seconds);
    return d.inHours > 0
        ? '${d.inHours}h ${d.inMinutes.remainder(60)}m'
        : '${d.inMinutes}m';
  }

  Widget badge(String label, Color color, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: color.withAlpha(18),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: color.withAlpha(35)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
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
  Widget panel(
    BuildContext context,
    String label,
    IconData icon,
    List<Widget> children, {
    String? caption,
  }) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppTheme.primary, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (caption != null) ...[
            const SizedBox(height: 12),
            Text(caption, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    ),
  );
  Widget field(BuildContext context, String label, String content) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 5),
        SelectableText(
          content,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppTheme.dark, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
  Widget metric(
    BuildContext context,
    String label,
    String content,
    String note,
    IconData icon,
  ) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Row(
              children: [
                Icon(icon, size: 19, color: AppTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            content,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final active = trip['status'] == 'active';
    final employee = value(trip['employee']?['name'], 'Employee');
    final visits = trip['visits'] as List? ?? [];
    final last = summary['last_log'] as Map?;
    final approval = trip['approval_status'];
    final journey = panel(context, 'Journey details', Icons.route_outlined, [
      field(context, 'Trip purpose', value(trip['purpose'], 'Field trip')),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: field(
              context,
              'Vehicle type',
              value(trip['vehicle_type_name'], 'Not specified'),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: field(
              context,
              'Registration',
              value(trip['vehicle_registration'], 'Not specified'),
            ),
          ),
        ],
      ),
      const Divider(height: 20),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.trip_origin, color: AppTheme.primary),
        title: const Text('Trip started'),
        subtitle: Text(date(trip['started_at'])),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          Icons.flag_outlined,
          color: active ? AppTheme.secondary : AppTheme.success,
        ),
        title: Text(active ? 'Trip in progress' : 'Trip ended'),
        subtitle: Text(
          active
              ? 'End time will appear when the trip is stopped.'
              : date(trip['ended_at']),
        ),
      ),
      const Divider(height: 24),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: field(
              context,
              'Start odometer',
              '${value(trip['start_odometer_km'], '—')} km',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: field(
              context,
              'End odometer',
              '${value(trip['end_odometer_km'], '—')} km',
            ),
          ),
        ],
      ),
    ]);
    final location = panel(
      context,
      'Latest device update',
      Icons.my_location_outlined,
      [
        if (last == null)
          const Text('No location or device samples received yet.')
        else ...[
          field(context, 'Recorded at', date(last['recorded_at'])),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: field(context, 'Latitude', value(last['latitude'], '—')),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: field(
                  context,
                  'Longitude',
                  value(last['longitude'], '—'),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              badge(
                '${value(last['accuracy_m'], '—')} m accuracy',
                AppTheme.secondary,
                Icons.gps_fixed,
              ),
              if (last['battery_percent'] != null)
                badge(
                  '${last['battery_percent']}% battery',
                  AppTheme.success,
                  Icons.battery_std,
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Refreshes every 30 seconds. The map shows verified GPS samples received by the server.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
    final visitPanel = panel(
      context,
      'Customer visits',
      Icons.storefront_outlined,
      [
        if (visits.isEmpty)
          const Text('No customer visits linked to this trip.'),
        for (var i = 0; i < visits.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == visits.length - 1 ? 0 : 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: AppTheme.primary.withAlpha(16),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value(
                          visits[i]['customer_name'] ??
                              visits[i]['business_name'],
                          'Customer',
                        ),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title(visits[i]['status']),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (onVisit != null)
                  IconButton(
                    tooltip: 'Update visit',
                    onPressed: () => onVisit!(visits[i] as Map),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
              ],
            ),
          ),
      ],
      caption:
          '${visits.length} planned · ${visits.where((v) => v['status'] == 'visited').length} visited',
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 900;
        final metrics = [
          metric(
            context,
            'GPS distance',
            '${value(summary['gps_distance_km'], '—')} km',
            'Verified route',
            Icons.route,
          ),
          metric(
            context,
            'Odometer distance',
            '${value(summary['odometer_distance_km'], '—')} km',
            'Start to closing reading',
            Icons.speed_outlined,
          ),
          metric(
            context,
            'Trip duration',
            duration,
            active ? 'Trip in progress' : 'Recorded journey time',
            Icons.schedule,
          ),
          metric(
            context,
            'Customer visits',
            '${visits.where((v) => v['status'] == 'visited').length} / ${visits.length}',
            'Visited / planned',
            Icons.storefront_outlined,
          ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.all(wide ? 26 : 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      badge(
                        active ? 'Trip active' : title(trip['status']),
                        active ? AppTheme.success : AppTheme.secondary,
                        active
                            ? Icons.radio_button_checked
                            : Icons.check_circle_outline,
                      ),
                      badge(
                        title(approval),
                        approval == 'approved'
                            ? AppTheme.success
                            : approval == 'rejected'
                            ? AppTheme.danger
                            : AppTheme.primary,
                        Icons.verified_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withAlpha(18),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.person_outline,
                          color: AppTheme.primary,
                          size: 27,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              employee,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Trip #$id · ${value(trip['employee']?['employee_id'], 'Field operations')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Wrap(spacing: 10, runSpacing: 10, children: actions),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = wide
                    ? 4
                    : constraints.maxWidth < 340
                    ? 1
                    : 2;
                return Column(
                  children: [
                    for (
                      var start = 0;
                      start < metrics.length;
                      start += columns
                    ) ...[
                      if (start > 0) const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (
                              var i = start;
                              i < start + columns && i < metrics.length;
                              i++
                            ) ...[
                              if (i > start) const SizedBox(width: 12),
                              Expanded(child: metrics[i]),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [map, const SizedBox(height: 20), visitPanel],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [journey, const SizedBox(height: 20), location],
                    ),
                  ),
                ],
              )
            else ...[
              map,
              const SizedBox(height: 20),
              journey,
              const SizedBox(height: 20),
              location,
              const SizedBox(height: 20),
              visitPanel,
            ],
            if (deviceStatus != null) ...[
              const SizedBox(height: 20),
              deviceStatus!,
            ],
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 12),
              child: Text(
                'Evidence & activity',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            evidence,
          ],
        );
      },
    );
  }
}
