import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import '../../services/api_service.dart';

Widget browserTripMap(String tripId, Map summary) =>
    BrowserTripMap(tripId: tripId, summary: summary);

class BrowserTripMap extends StatefulWidget {
  const BrowserTripMap({
    super.key,
    required this.tripId,
    required this.summary,
  });
  final String tripId;
  final Map summary;
  @override
  State<BrowserTripMap> createState() => _BrowserTripMapState();
}

class _BrowserTripMapState extends State<BrowserTripMap> {
  static int nextId = 0;
  late final String viewType = 'trip-map-${nextId++}';
  late final web.HTMLIFrameElement frame;
  StreamSubscription<web.Event>? loaded;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    frame = web.HTMLIFrameElement()
      ..title = 'Google Maps trip route'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.border = '0';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (_) => frame);
    loaded = frame.onLoad.listen((_) {
      if (mounted) {
        setState(() => loading = false);
        update();
      }
    });
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      // Fetch through authenticated API; never place bearer tokens in iframe URLs.
      final html = await ApiService().getTripMapHtml(widget.tripId);
      if (!mounted) return;
      frame.srcdoc = html.toJS;
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error =
              'Could not load Google Maps. Check your connection and retry.';
        });
      }
    }
  }

  void update() {
    frame.contentWindow?.postMessage(
      jsonEncode({'type': 'metis-trip-route', 'summary': widget.summary}).toJS,
      web.window.location.origin.toJS,
    );
  }

  @override
  void didUpdateWidget(covariant BrowserTripMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    update();
  }

  @override
  void dispose() {
    loaded?.cancel();
    frame.srcdoc = ''.toJS;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        ListTile(
          leading: const Icon(Icons.map_outlined),
          title: const Text('Recorded route'),
          trailing: IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload map',
          ),
        ),
        if (loading && error == null) const LinearProgressIndicator(),
        if (error != null)
          Padding(padding: const EdgeInsets.all(20), child: Text(error!))
        else
          SizedBox(height: 420, child: HtmlElementView(viewType: viewType)),
      ],
    ),
  );
}
