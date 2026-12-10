import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/services/api_service.dart';

class OrderFileAdapter implements HttpClientAdapter {
  bool jsonInsteadOfPdf = false;
  bool reject = false;
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions request,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(request);
    if (reject) {
      return ResponseBody.fromString(
        jsonEncode({'message': 'Document is not available for this order.'}),
        422,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (request.path.contains('import-')) {
      return ResponseBody.fromString(
        jsonEncode({'preview': [], 'message': 'Imported'}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (jsonInsteadOfPdf) {
      return ResponseBody.fromString(
        jsonEncode({'error': 'Not a PDF'}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    return ResponseBody.fromBytes(
      utf8.encode('%PDF-1.4 fixture'),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/pdf'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'auth_token': 'fixture-token',
      'session_user_id': '1',
    }),
  );
  test(
    'documents use bearer auth and array-compatible bulk identifiers',
    () async {
      final adapter = OrderFileAdapter();
      final api = ApiService(
        client: Dio(BaseOptions(baseUrl: 'https://fixture.invalid/api'))
          ..httpClientAdapter = adapter,
      );
      final bytes = await api.downloadOrderFile(
        '/orders/bulk-print',
        query: {
          'order_ids': [1, 2],
          'type': 'invoice',
        },
      );
      expect(utf8.decode(bytes), startsWith('%PDF'));
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer fixture-token',
      );
      expect(adapter.requests.single.uri.queryParametersAll['order_ids[]'], [
        '1',
        '2',
      ]);
    },
  );
  test('CSV import preview and commit send identical files and correct preview marker', () async {
    final adapter = OrderFileAdapter();
    final api = ApiService(client: Dio()..httpClientAdapter = adapter);
    final bytes = Uint8List.fromList(utf8.encode('tracking_id\n000123\n'));
    await api.importOrderCsv('deliver', bytes, 'orders.csv', preview: true);
    await api.importOrderCsv('deliver', bytes, 'orders.csv', preview: false);
    final preview = adapter.requests.first.data as FormData;
    final commit = adapter.requests.last.data as FormData;
    expect(Map.fromEntries(preview.fields)['preview'], '1');
    expect(Map.fromEntries(commit.fields).containsKey('preview'), isFalse);
    expect(preview.files.single.key, 'file');
    expect(commit.files.single.value.filename, 'orders.csv');
    expect(preview.files.single.value.length, bytes.length);
    expect(commit.files.single.value.length, bytes.length);
  });
  test('JSON and rejected documents are surfaced as errors instead of saved as files', () async {
    final adapter = OrderFileAdapter()..jsonInsteadOfPdf = true;
    final api = ApiService(client: Dio()..httpClientAdapter = adapter);
    await expectLater(
      api.downloadOrderFile('/orders/1/invoice-pdf'),
      throwsA(isA<ApiActionException>()),
    );
    adapter.reject = true;
    await expectLater(
      api.downloadOrderFile('/orders/1/invoice-pdf'),
      throwsA(
        isA<ApiActionException>().having(
          (e) => e.message,
          'message',
          'Document is not available for this order.',
        ),
      ),
    );
  });
}
