import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';

void main() {
  test('fetch products raw', () async {
    try {
      final dio = Dio(
        BaseOptions(
          baseUrl: 'http://127.0.0.1:8000/api',
          headers: {
            'Accept': 'application/json',
            'Authorization':
                'Bearer ${const String.fromEnvironment('METIS_TEST_TOKEN')}',
          },
        ),
      );
      final response = await dio.get('/products');
      debugPrint('Status: ${response.statusCode}');
      final products = response.data['data'] as List;
      debugPrint('Count: ${products.length}');
      for (var p in products) {
        debugPrint('Image for ${p["name"]}: ${p["image"]}');
      }
    } catch (e) {
      debugPrint('Error: $e');
      if (e is DioException) {
        debugPrint('Response: ${e.response?.data}');
      }
    }
  });
}
