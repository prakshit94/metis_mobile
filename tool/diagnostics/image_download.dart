import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

void main() async {
  try {
    final dio = Dio();
    final res = await dio.get(
      'http://127.0.0.1:8000/storage/products/seed-cot-001-1790493320.png',
    );
    debugPrint('Status: ${res.statusCode}');
  } catch (e) {
    debugPrint('Error: $e');
  }
}
