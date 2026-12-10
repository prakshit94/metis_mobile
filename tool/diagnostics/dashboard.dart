import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

void main() async {
  try {
    final dio = Dio();
    // Login
    final loginRes = await dio.post(
      'http://127.0.0.1:8000/api/auth/login',
      data: {'email': 'admin@example.com', 'password': 'password'},
    );
    final token = loginRes.data['token'];

    dio.options.headers['Authorization'] = 'Bearer $token';
    final res = await dio.get('http://127.0.0.1:8000/api/dashboard');
    debugPrint('${res.data}');
  } catch (e) {
    if (e is DioException) {
      debugPrint('Error: ${e.response?.data}');
    } else {
      debugPrint('Error: $e');
    }
  }
}
