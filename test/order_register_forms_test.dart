import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_management/order_action_form.dart';
import 'package:metis_mobile/features/order_management/order_import_screen.dart';
import 'package:metis_mobile/features/order_management/order_trend_chart.dart';
import 'package:metis_mobile/theme/app_theme.dart';

import 'order_register_workflow_test.dart' show RegisterApi;

class ImportFixture extends RegisterApi {
  final phases = <bool>[];
  @override
  Future<Map<String, dynamic>> importOrderCsv(
    String type,
    Uint8List bytes,
    String filename, {
    required bool preview,
  }) async {
    phases.add(preview);
    return preview
        ? {
            'preview': [
              {
                'order_no': 'ORDER-1',
                'is_valid': true,
                'customer': 'Buyer',
                'current_status': 'dispatched',
                'upcoming_status': 'delivered',
                'tracking_no': '000123',
              },
              {
                'order_no': 'INVALID',
                'is_valid': false,
                'error': 'Order not found',
              },
            ],
          }
        : {'success': true, 'message': 'Success: 1, Skipped: 1'};
  }
}

void main() {
  testWidgets(
    'return form groups repeated product lines and requires a reason',
    (tester) async {
      final api = RegisterApi();
      final order = api.record(1);
      order['items'] = [
        ...(order['items'] as List),
        {
          'product_id': 8,
          'quantity': 1,
          'product': {'name': 'Gift line'},
        },
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: OrderActionForm(
            action: 'return',
            order: order,
            metadata: api.metadata,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ordered: 3.0'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Request return'));
      await tester.pumpAndSettle();
      expect(find.text('Select a reason'), findsOneWidget);
    },
  );
  testWidgets(
    'ready-to-ship does not fallback to global carriers when no village service is mapped',
    (tester) async {
      final api = RegisterApi();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: OrderActionForm(
            action: 'ship',
            order: api.record(1),
            metadata: api.metadata,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('No active carrier is mapped'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Ready to ship'),
            )
            .onPressed,
        isNull,
      );
    },
  );
  testWidgets(
    'native chart switches between order count and booked value at phone width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: OrderTrendChart(
                points: [
                  {'date': 'Mon', 'orders': 2, 'revenue': 350},
                  {'date': 'Tue', 'orders': 3, 'revenue': 500},
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Order value'));
      await tester.pumpAndSettle();
      expect(find.text('Mon · ₹350.00'), findsOneWidget);
    },
  );
  testWidgets(
    'CSV preview never commits before explicit confirmation and displays partial results',
    (tester) async {
      final api = ImportFixture();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: OrderImportScreen(
            api: api,
            type: 'deliver',
            initialBytes: Uint8List.fromList([1, 2, 3]),
            initialFilename: 'orders.csv',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.phases, [true]);
      await tester.tap(find.text('Review & confirm import'));
      await tester.pumpAndSettle();
      expect(api.phases, [true]);
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(api.phases, [true]);
      await tester.tap(find.text('Review & confirm import'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm import'));
      await tester.pumpAndSettle();
      expect(api.phases, [true, false]);
      await tester.scrollUntilVisible(
        find.text('Success: 1, Skipped: 1'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Success: 1, Skipped: 1'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    },
  );
}
