import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import 'order_register_policy.dart';
import 'order_register_widgets.dart';

class OrderImportScreen extends StatefulWidget {
  const OrderImportScreen({
    super.key,
    required this.api,
    required this.type,
    this.initialBytes,
    this.initialFilename,
  });
  final ApiService api;
  final String type;
  final Uint8List? initialBytes;
  final String? initialFilename;
  @override
  State<OrderImportScreen> createState() => _OrderImportScreenState();
}

class _OrderImportScreenState extends State<OrderImportScreen> {
  Uint8List? bytes;
  String? filename;
  List<Map<String, dynamic>>? preview;
  bool busy = false;
  bool completed = false;
  String? error;
  String? result;
  @override
  void initState() {
    super.initState();
    if (widget.initialBytes != null && widget.initialFilename != null) {
      bytes = widget.initialBytes;
      filename = widget.initialFilename;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) loadPreview();
      });
    }
  }

  Future<void> pick() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );
      if (files.isEmpty || !mounted) return;
      final file = files.single;
      if ((await file.length() ?? 10485761) > 10 * 1024 * 1024) {
        setState(() => error = 'Select a CSV up to 10 MB.');
        return;
      }
      final selected = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        bytes = selected;
        filename = file.name;
        preview = null;
        error = null;
        result = null;
        completed = false;
      });
      await loadPreview();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiActionException
              ? e.message
              : 'Could not read this CSV file. Retry.',
        );
      }
    }
  }

  Future<void> loadPreview() async {
    if (bytes == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await widget.api.importOrderCsv(
        widget.type,
        bytes!,
        filename!,
        preview: true,
      );
      if (mounted) setState(() => preview = orderRows(response['preview']));
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiActionException
              ? e.message
              : 'Preview failed. No orders have been updated.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> commit() async {
    if (busy || completed || bytes == null || preview == null) return;
    final valid = preview!.where((p) => orderFlag(p['is_valid'])).length;
    if (valid == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm CSV update'),
        content: Text(
          'Submit this exact file to ${widget.type == 'deliver' ? 'deliver' : 'return'} $valid valid orders? Every row will be checked again before updating. Invalid or changed rows may be skipped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm import'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final response = await widget.api.importOrderCsv(
        widget.type,
        bytes!,
        filename!,
        preview: false,
      );
      if (mounted) {
        setState(() {
          completed = true;
          result = orderText(response['message'], 'Import completed.');
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiActionException
              ? e.message
              : 'Import could not be completed. Your preview is retained.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget previewRow(Map<String, dynamic> row) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: OrderPanel(
      title: orderText(row['order_no'], orderText(row['reference'])),
      icon: orderFlag(row['is_valid'])
          ? Icons.check_circle_outline
          : Icons.error_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OrderInfo('Customer', row['customer']),
          OrderInfo('Tracking ID', row['tracking_no']),
          OrderInfo(
            'Transition',
            '${orderText(row['current_status'])} → ${orderText(row['upcoming_status'])}',
          ),
          if (row['error'] != null)
            Text(
              '${row['error']}',
              style: const TextStyle(color: AppTheme.danger),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          'Import ${widget.type == 'deliver' ? 'deliveries' : 'returns'}',
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: completed
              ? FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Done'),
                )
              : FilledButton(
                  onPressed:
                      busy ||
                          preview == null ||
                          !preview!.any((p) => orderFlag(p['is_valid']))
                      ? null
                      : commit,
                  child: const Text('Review & confirm import'),
                ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList.list(
              children: [
                Text(
                  'Preview every row before updating orders.',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Use the order-number or tracking-ID template. The preview shows valid rows and any errors before you confirm.',
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: busy ? null : pick,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text(filename ?? 'Choose CSV file'),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null)
                  Column(
                    children: [
                      Text(
                        error!,
                        style: const TextStyle(color: AppTheme.danger),
                      ),
                      if (preview == null && bytes != null)
                        TextButton(
                          onPressed: busy ? null : loadPreview,
                          child: const Text('Retry preview'),
                        ),
                    ],
                  ),
                if (result != null)
                  OrderPanel(
                    title: 'Import result',
                    child: SelectableText(result!),
                  ),
                if (preview != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    '${preview!.where((p) => orderFlag(p['is_valid'])).length} valid · ${preview!.where((p) => !orderFlag(p['is_valid'])).length} invalid',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.builder(
              itemCount: preview?.length ?? 0,
              itemBuilder: (_, i) => previewRow(preview![i]),
            ),
          ),
        ],
      ),
    ),
  );
}
