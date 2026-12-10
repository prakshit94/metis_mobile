import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metis_mobile/features/order_entry/order_display.dart';
import 'package:metis_mobile/features/order_entry/order_address_editor.dart';
import 'package:metis_mobile/services/api_service.dart';

const village = {
  'id': 15,
  'village_name': 'Rampur',
  'post_so_name': 'Central SO',
  'taluka_name': 'Olpad',
  'district_name': 'Surat',
  'state_name': 'Gujarat',
  'pincode': '395005',
};

class VillageFixture extends ApiService {
  @override
  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async => {
    'data': [village],
  };
}

void main() {
  test(
    'complete addresses include both street lines and nested village geography',
    () {
      final text = fullOrderAddress({
        'address_line_1': 'House 42',
        'address_line_2': 'Near school',
        'village': village,
        'city': 'City extension',
      });
      for (final value in [
        'House 42',
        'Near school',
        'Rampur',
        'Central SO',
        'Olpad',
        'Surat',
        'Gujarat',
        '395005',
        'City extension',
      ]) {
        expect(text, contains(value));
      }
      expect(text, isNot(contains('null')));
      expect(
        fullOrderAddress({
          'post_office': 'Fallback PO',
          'district': 'Fallback district',
        }),
        contains('Fallback PO'),
      );
    },
  );
  testWidgets(
    'village search and selected village retain all geographic details',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: OrderAddressEditor(api: VillageFixture(), customerId: 1),
        ),
      );
      final input = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.labelText == 'Search village or pincode',
      );
      await tester.enterText(input, 'Rampur');
      await tester.pumpAndSettle();
      expect(find.text(villageDetails(village)), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Rampur'));
      await tester.pumpAndSettle();
      expect(
        find.text('Selected village: ${villageDetails(village)}'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'product thumbnail resolves backend storage URL and has an accessible label',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OrderProductImage(
              product: {
                'id': 4,
                'name': 'Nutrition',
                'image_url': '/storage/products/crop.png',
              },
            ),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      final url = (image.image as NetworkImage).url;
      expect(
        url,
        '${Uri.parse(ApiService.effectiveBaseUrl).origin}/storage/products/crop.png',
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label == 'Product image: Nutrition',
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
