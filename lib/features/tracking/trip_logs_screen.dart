import 'dart:typed_data';
import 'dart:async';

import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../theme/app_theme.dart';
import 'tracking_store.dart';
import 'tracking_service.dart';

import 'package:flutter/material.dart';

import '../../services/api_service.dart';

class TripLogsScreen extends StatefulWidget {
  const TripLogsScreen({super.key, required this.trip});
  final String trip;
  @override
  State<TripLogsScreen> createState() => _TripLogsScreenState();
}

class _TripLogsScreenState extends State<TripLogsScreen> {
  final api = ApiService();
  int page = 1;
  int last = 1;
  bool loading = false;
  String? error;
  List<Map> logs = [];
  bool local = false;
  Timer? refresh;
  @override
  void dispose() {
    refresh?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    load();
    refresh = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!loading) load();
    });
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      List<Map> records;
      int pages;
      if (local) {
        final owner = context.read<AuthProvider>().user!['id'].toString();
        final store = TrackingStore();
        final count = await store.localLogCount(owner, widget.trip);
        pages = ((count + 199) ~/ 200).clamp(1, 999999);
        page = page.clamp(1, pages);
        records = await store.localLogs(owner, widget.trip, page: page);
      } else {
        final data = await api.getTripLogs(widget.trip, page: page);
        records = (data['data'] as List).cast<Map>();
        pages = (data['last_page'] as num?)?.toInt() ?? 1;
      }
      if (!mounted) return;
      setState(() {
        logs = records;
        last = pages;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not load logs. Check connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Location & device timeline')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (trackingSupported) ...[
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Backend logs'),
                selected: !local,
                onSelected: loading
                    ? null
                    : (_) {
                        local = false;
                        page = 1;
                        load();
                      },
              ),
              ChoiceChip(
                label: const Text('This device'),
                selected: local,
                onSelected: loading
                    ? null
                    : (_) {
                        local = true;
                        page = 1;
                        load();
                      },
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Text(
          local
              ? "Pending uploads appear first, followed by today's synced logs. Older unsynced logs are retained until confirmed."
              : 'These logs are confirmed records fetched from the backend database.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (loading)
          const LinearProgressIndicator()
        else if (error != null) ...[
          Text(error!),
          TextButton(onPressed: load, child: const Text('Retry')),
        ] else ...[
          if (logs.isEmpty)
            Text(
              local
                  ? 'No locally retained logs. This view keeps today’s confirmed logs and all pending uploads.'
                  : 'No logs received by the server yet. Offline samples remain on the recording device until synced.',
            ),
          for (final log in logs)
            Card(
              child: ExpansionTile(
                title: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('${log['event']}'),
                    LogSyncBadge(
                      synced: !local || log['local_synced_at'] != null,
                    ),
                  ],
                ),
                subtitle: Text(
                  '${log['recorded_at']}\n${local
                      ? log['local_synced_at'] != null
                            ? 'Backend confirmed: ${log['local_synced_at']}'
                            : 'Stored locally · waiting for backend confirmation'
                      : 'Received: ${log['received_at'] ?? 'Unknown'}'}',
                ),
                children: [
                  for (final entry in log.entries.where((e) => e.value != null))
                    ListTile(
                      dense: true,
                      title: Text(entry.key.toString().replaceAll('_', ' ')),
                      subtitle: SelectableText('${entry.value}'),
                    ),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: page > 1
                    ? () {
                        page--;
                        load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Text('$page / $last'),
              IconButton(
                onPressed: page < last
                    ? () {
                        page++;
                        load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class LogSyncBadge extends StatelessWidget {
  const LogSyncBadge({super.key, required this.synced});
  final bool synced;
  @override
  Widget build(BuildContext context) {
    final color = synced ? AppTheme.success : AppTheme.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            synced ? Icons.check_circle_outline : Icons.schedule,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            synced ? 'Synced' : 'Pending upload',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class TripPhotoTile extends StatelessWidget {
  const TripPhotoTile({super.key, required this.trip, required this.photo});
  final String trip;
  final Map photo;
  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.photo_outlined),
    title: Text('${photo['kind']} photo'),
    subtitle: Text(
      '${photo['captured_at'] ?? ''} • ${photo['odometer_km'] ?? '—'} km',
    ),
    trailing: const Icon(Icons.open_in_full),
    onTap: () {
      final future = ApiService().getTripPhoto(trip, '${photo['id']}');
      showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close),
                ),
              ),
              Flexible(
                child: FutureBuilder<List<int>>(
                  future: future,
                  builder: (_, snapshot) {
                    if (snapshot.hasError) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Could not load photo. Please retry.'),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      );
                    }
                    return InteractiveViewer(
                      child: Image.memory(
                        Uint8List.fromList(snapshot.data!),
                        errorBuilder: (_, e, st) =>
                            const Text('Image unavailable'),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
