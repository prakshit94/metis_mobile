import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'trip_route_map_web_stub.dart'
    if (dart.library.js_interop) 'trip_route_map_web.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../services/api_service.dart';
import 'tracking_service.dart';

class TripRouteMap extends StatefulWidget {
  const TripRouteMap({super.key, required this.tripId, required this.summary});
  final String tripId;
  final Map summary;
  @override
  State<TripRouteMap> createState() => _TripRouteMapState();
}

class _TripRouteMapState extends State<TripRouteMap> {
  WebViewController? controller;
  String? error;
  bool ready = false;
  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    if (!trackingSupported) return;
    final uri = Uri.parse(
      '${ApiService.effectiveBaseUrl}/trips/${widget.tripId}/mobile-map',
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final token = prefs.getString('auth_token');
    if (!mounted) return;
    if (token == null) {
      setState(() => error = 'Sign in to view the route.');
      return;
    }
    final view = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) =>
              Uri.parse(request.url).origin == uri.origin
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onPageFinished: (_) {
            if (mounted) {
              setState(() => ready = true);
              update();
            }
          },
          onWebResourceError: (event) {
            if (mounted && event.isForMainFrame == true) {
              setState(
                () => error =
                    'Route map unavailable. Check your connection and retry.',
              );
            }
          },
          onHttpError: (event) {
            if (mounted && event.request?.uri.path == uri.path) {
              setState(
                () => error = 'Map access failed. Refresh your session or check backend deployment.',
              );
            }
          },
        ),
      );
    setState(() {
      controller = view;
      error = null;
      ready = false;
    });
    await view.loadRequest(
      uri,
      headers: {'Authorization': 'Bearer $token', 'X-App-Source': 'mobile'},
    );
  }

  Future<void> update() async {
    if (!ready || controller == null) return;
    try {
      await controller!.runJavaScript(
        'window.updateRoute && window.updateRoute(${jsonEncode(widget.summary)});',
      );
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Unable to refresh route. Retry the map.');
      }
    }
  }

  @override
  void didUpdateWidget(covariant TripRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    update();
  }

  @override
  Widget build(BuildContext context) => kIsWeb
      ? browserTripMap(widget.tripId, widget.summary)
      : Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: const Text('Recorded route'),
                trailing: IconButton(
                  onPressed: initialize,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Reload map',
                ),
              ),
              if (!trackingSupported)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'The embedded Google map is available on Android and iOS.',
                  ),
                )
              else if (error != null)
                Padding(padding: const EdgeInsets.all(20), child: Text(error!))
              else if (controller != null)
                SizedBox(
                  height: 380,
                  child: WebViewWidget(controller: controller!),
                ),
              if (trackingSupported && !ready && error == null)
                const LinearProgressIndicator(),
            ],
          ),
        );
}
