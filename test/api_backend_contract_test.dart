import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/services/api_service.dart';

class ContractAdapter implements HttpClientAdapter {
  ContractAdapter(this.respond);
  final Object Function(RequestOptions) respond;
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(respond(options)),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'catalog retrieves every backend page and deduplicates moving records',
    () async {
      final adapter = ContractAdapter(
        (request) => {
          'data': request.queryParameters['page'] == 1
              ? [
                  {'id': 1},
                  {'id': 2},
                ]
              : [
                  {'id': 2},
                  {'id': 3},
                ],
          'last_page': 2,
        },
      );
      final client = Dio()..httpClientAdapter = adapter;
      final records = await ApiService(client: client).getProducts();
      expect(records.map((r) => r['id']).toList(), [1, 2, 3]);
      expect(adapter.requests.map((r) => r.queryParameters['page']).toList(), [
        1,
        2,
      ]);
      expect(adapter.requests.first.queryParameters['perPage'], 100);
    },
  );
  test('trip start submits customer ids as multipart array fields', () async {
    final adapter = ContractAdapter(
      (_) => {
        'data': {'id': 44},
      },
    );
    final client = Dio()..httpClientAdapter = adapter;
    await ApiService(client: client).startTrip(
      {
        'client_id': 'client',
        'customer_ids': [7, 9],
      },
      [1, 2, 3],
      'photo.jpg',
    );
    final form = adapter.requests.single.data as FormData;
    expect(
      form.fields
          .where((e) => e.key == 'customer_ids[]')
          .map((e) => e.value)
          .toList(),
      ['7', '9'],
    );
    expect(form.fields.any((e) => e.key == 'customer_ids'), false);
  });
  test(
    'trip option response preserves customer selection permission',
    () async {
      final client = Dio()
        ..httpClientAdapter = ContractAdapter(
          (_) => {
            'data': [
              {'id': 1, 'kind': 'purpose', 'name': 'Visit'},
            ],
            'can_select_customers': true,
          },
        );
      final api = ApiService(client: client);
      await api.getTripOptions();
      expect(api.canSelectTripCustomers, true);
    },
  );
  test('order phone lookup follows the backend customer redirect, not directory filters', () async {
    final adapter = ContractAdapter((request) {
      if (request.path == '/customers/search-by-phone') {
        return {
          'found': true,
          'redirect': '/admin/orders/create?customer_id=90626',
        };
      }
      return {
        'initialCustomer': {'id': 90626, 'phone': '9876543210'},
      };
    });
    final api = ApiService(client: Dio()..httpClientAdapter = adapter);
    final customers = await api.searchOrderCustomers('9876543210');
    expect(customers.single['id'], 90626);
    expect(adapter.requests.first.queryParameters['phone'], '9876543210');
    expect(adapter.requests.last.path, '/orders/create-options');
    expect(adapter.requests.last.queryParameters['customer_id'], 90626);
  });
  test('unknown phone does not request customer options', () async {
    final adapter = ContractAdapter((_) => {'found': false});
    final api = ApiService(client: Dio()..httpClientAdapter = adapter);
    expect(await api.searchOrderCustomers('9876543210'), isEmpty);
    expect(adapter.requests, hasLength(1));
  });
}
