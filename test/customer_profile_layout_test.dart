import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/screens/customers_screen.dart';
import 'package:metis_mobile/theme/app_theme.dart';

void main() {
  testWidgets(
    'customer editing fits a 320px phone including agricultural inputs and actions',
    (tester) async {
      tester.view.physicalSize = const Size(320, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CustomersScreen(
            initialCustomer: {
              'id': 1,
              'firstname': 'Asha',
              'lastname': 'Patel',
              'phone': '9876543210',
              'land_unit': 'acre',
              'addresses': [],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsOneWidget);
      expect(find.text('Land Unit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
