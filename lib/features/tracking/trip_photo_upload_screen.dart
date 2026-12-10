import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../components/workspace/workspace_body.dart';
import '../../services/api_service.dart';

class TripPhotoUploadScreen extends StatefulWidget {
  const TripPhotoUploadScreen({
    super.key,
    required this.trip,
    required this.api,
  });
  final String trip;
  final ApiService api;
  @override
  State<TripPhotoUploadScreen> createState() => _TripPhotoUploadScreenState();
}

class _TripPhotoUploadScreenState extends State<TripPhotoUploadScreen> {
  final form = GlobalKey<FormState>();
  final odometer = TextEditingController(), caption = TextEditingController();
  Uint8List? bytes;
  String? filename, error;
  String kind = 'trip';
  bool busy = false;
  @override
  void dispose() {
    odometer.dispose();
    caption.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    try {
      final selected = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (!mounted || selected.isEmpty) return;
      final file = selected.single;
      final length = await file.length();
      if (length == null || length <= 0 || length > 10 * 1024 * 1024) {
        throw StateError('Select a readable image up to 10 MB.');
      }
      final data = await file.readAsBytes();
      if (mounted) {
        setState(() {
          bytes = data;
          filename = file.name;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not read the photo. Select a JPEG, PNG or WebP image up to 10 MB.',
        );
      }
    }
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (bytes == null) {
      setState(() => error = 'Select a photo first.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.uploadTripPhoto(
        widget.trip,
        {
          'kind': kind,
          'captured_at': DateTime.now().toUtc().toIso8601String(),
          if (odometer.text.trim().isNotEmpty)
            'odometer_km': odometer.text.trim(),
          if (caption.text.trim().isNotEmpty) 'caption': caption.text.trim(),
        },
        bytes!,
        filename!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Upload was not confirmed. Check your connection and whether trip evidence is locked, then retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Add trip evidence')),
      body: WorkspaceBody(
        maxWidth: 720,
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const WorkspaceHeading(
                title: 'Capture the details',
                subtitle: 'Attach an odometer or journey photo to your trip.',
                icon: Icons.add_photo_alternate_outlined,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: kind,
                        decoration: const InputDecoration(
                          labelText: 'Photo type',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'trip',
                            child: Text('Journey photo'),
                          ),
                          DropdownMenuItem(
                            value: 'start',
                            child: Text('Starting odometer'),
                          ),
                          DropdownMenuItem(
                            value: 'end',
                            child: Text('Closing odometer'),
                          ),
                        ],
                        onChanged: busy
                            ? null
                            : (v) => setState(() => kind = v!),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: odometer,
                        enabled: !busy,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Odometer (km, optional)',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final n = double.tryParse(v);
                          return n == null ||
                                  !n.isFinite ||
                                  n < 0 ||
                                  n > 9999999999 ||
                                  !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(v)
                              ? 'Enter a valid reading with up to 2 decimal places'
                              : null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: caption,
                        enabled: !busy,
                        maxLength: 255,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Caption (optional)',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: busy ? null : pick,
                        icon: const Icon(Icons.photo_outlined),
                        label: Text(filename ?? 'Choose photo'),
                      ),
                      const SizedBox(height: 8),
                      const Text('JPEG, PNG or WebP · up to 10 MB'),
                      if (bytes != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Image.memory(
                            bytes!,
                            height: 200,
                            errorBuilder: (_, e, s) =>
                                const Text('Preview unavailable'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: busy ? null : save,
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(busy ? 'Uploading…' : 'Upload evidence'),
              ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    ),
  );
}
