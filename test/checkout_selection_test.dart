import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_entry/checkout_selection_dialog.dart';
import 'package:metis_mobile/theme/app_theme.dart';

void main() {
  testWidgets(
    'delivery popup requires warehouse, shipping and separate billing before continuing',
    (tester) async {
      Map<String, dynamic>? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showDialog<Map<String, dynamic>>(
                    context: context,
                    builder: (_) => const CheckoutSelectionDialog(
                      warehouses: [
                        {'id': 2, 'name': 'Main warehouse'},
                      ],
                      addresses: [
                        {
                          'id': 11,
                          'label': 'Farm',
                          'address_line_1': 'Farm road',
                        },
                        {
                          'id': 12,
                          'label': 'Office',
                          'address_line_1': 'Office road',
                        },
                      ],
                      sameAddress: false,
                    ),
                  );
                },
                child: const Text('Review'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue to review'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(find.text('Select Warehouse to continue'), findsOneWidget);
      expect(find.text('Select Shipping address to continue'), findsOneWidget);
      expect(find.text('Select Billing address to continue'), findsOneWidget);
      Future<void> choose(String key, String value) async {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        await tester.tap(find.text(value).last);
        await tester.pumpAndSettle();
      }

      await choose('Warehouse-null', 'Main warehouse');
      await choose('Shipping address-null', 'Farm');
      await choose('Billing address-null', 'Office');
      await tester.tap(find.text('Continue to review'));
      await tester.pumpAndSettle();
      expect(result, {
        'warehouse': '2',
        'shipping': '11',
        'billing': '12',
        'same_address': false,
      });
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'no saved address provides an add-address action without allowing review',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: CheckoutSelectionDialog(
            warehouses: const [
              {'id': 2, 'name': 'Main'},
            ],
            addresses: const [],
            sameAddress: true,
          ),
        ),
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Continue to review'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Add address'), findsOneWidget);
    },
  );
}
