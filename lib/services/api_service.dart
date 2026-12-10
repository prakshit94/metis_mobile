import 'dart:convert';

import 'backend_configuration.dart';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiActionException implements Exception {
  const ApiActionException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiService {
  bool _canSelectTripCustomers = false;
  bool get canSelectTripCustomers => _canSelectTripCustomers;
  static final sessionExpired = ValueNotifier<int>(0);
  // Override for a deployed backend or a physical device with
  // --dart-define=METIS_API_BASE_URL=https://host.example/api.
  static const String baseUrl = String.fromEnvironment(
    'METIS_API_BASE_URL',
    defaultValue: '',
  );

  static String get effectiveBaseUrl => BackendConfiguration.current;

  static Dio _defaultClient() => Dio(
    BaseOptions(
      baseUrl: effectiveBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Accept': 'application/json', 'X-App-Source': 'mobile'},
    ),
  );

  final Dio _dio;
  String? trackingBackend;

  ApiService({Dio? client, bool? useConfiguredBackend})
    : _dio = client ?? _defaultClient() {
    final configured = useConfiguredBackend ?? client == null;
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.reload();
            final token = prefs.getString('auth_token');
            // Ignore responses from credentials replaced by a newer login.
            if ((!configured ||
                    error.requestOptions.extra['backend'] ==
                        prefs.getString(BackendConfiguration.preferenceKey) ||
                    error.requestOptions.extra['backend'] ==
                            BackendConfiguration.defaultUrl &&
                        prefs.getString(BackendConfiguration.preferenceKey) ==
                            null) &&
                token != null &&
                error.requestOptions.headers['Authorization'] ==
                    'Bearer $token') {
              await prefs.remove('auth_token');
              sessionExpired.value++;
            }
          }
          handler.next(error);
        },
        onResponse: (response, handler) async {
          if (configured) {
            await BackendConfiguration.load();
            if (response.requestOptions.extra['backend'] !=
                BackendConfiguration.current) {
              return handler.reject(
                DioException(
                  requestOptions: response.requestOptions,
                  type: DioExceptionType.cancel,
                  message: 'Server changed. Please sign in again.',
                ),
              );
            }
          }
          handler.next(response);
        },
        onRequest: (options, handler) async {
          if (configured) {
            await BackendConfiguration.load();
            options.baseUrl = BackendConfiguration.current;
            options.extra['backend'] = BackendConfiguration.current;
          }
          final prefs = await SharedPreferences.getInstance();
          await prefs.reload();
          final requestBackend = configured
              ? BackendConfiguration.normalize(
                  prefs.getString(BackendConfiguration.preferenceKey) ??
                      BackendConfiguration.defaultUrl,
                )
              : options.baseUrl;
          if (configured) {
            options.baseUrl = requestBackend;
            options.extra['backend'] = requestBackend;
          }
          final token = prefs.getString('auth_token');
          final expectedOwner = options.extra['trackingOwner'];
          if (configured &&
              expectedOwner != null &&
              trackingBackend != null &&
              trackingBackend != requestBackend) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
                message: 'Tracking server changed',
              ),
            );
          }
          if (expectedOwner != null &&
              (token == null ||
                  prefs.getString('session_user_id') != expectedOwner)) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
                message: 'Tracking session changed',
              ),
            );
          }
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          } else if (configured) {
            options.headers.remove('Authorization');
          }
          return handler.next(options);
        },
      ),
    );
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );
      final body = response.data;
      if (body is! Map<String, dynamic>) {
        throw const FormatException('Unexpected login response');
      }
      if (body['two_factor_required'] == true) return body;
      final token = body['token']?.toString().trim();
      if (token == null || token.isEmpty) {
        throw const FormatException(
          'Login response did not include an access token',
        );
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', token);
      return body;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> twoFactor(
    String action,
    String challenge, {
    String? code,
    String? method,
  }) async {
    if (!['enroll', 'email', 'challenge'].contains(action)) {
      throw ArgumentError('Invalid authentication action');
    }
    final response = await _dio.post(
      '/auth/two-factor/$action',
      data: {'challenge_token': challenge, 'code': ?code, 'method': ?method},
    );
    if (response.data is! Map) {
      throw const FormatException('Invalid authentication response');
    }
    final result = Map<String, dynamic>.from(response.data);
    if (action == 'challenge') {
      final token = result['token'];
      if (token is! String || token.trim().isEmpty) {
        throw const FormatException('Missing access token');
      }
      await (await SharedPreferences.getInstance()).setString(
        'auth_token',
        token,
      );
    }
    return result;
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (e) {
      // Ignore errors on logout
    } finally {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
    }
  }

  Future<List<dynamic>> getSalesCatalog() async {
    try {
      return await getProducts(forSales: true);
    } on DioException catch (error) {
      // Product-only viewers keep read access; order permissions stay enforced by Laravel.
      if (error.response?.statusCode != 403) rethrow;
      return getProducts();
    }
  }

  Future<List<dynamic>> getProducts({bool forSales = false}) async {
    final products = <dynamic>[];
    final ids = <String>{};
    var page = 1;
    while (true) {
      final response = await _dio.get(
        forSales ? '/products-search-api' : '/products',
        queryParameters: {
          'perPage': 100,
          'page': page,
          if (forSales) 'exclude_future_orders': 1,
        },
      );
      final body = response.data;
      dynamic envelope = body;
      if (body is Map && body['data'] is Map) envelope = body['data'];
      final dynamic records = envelope is List
          ? envelope
          : envelope is Map
          ? envelope['data'] ?? envelope['products']
          : null;
      if (records is! List) {
        throw const FormatException('Unexpected product catalog response');
      }
      for (final record in records) {
        if (record is! Map || record['id'] == null) {
          throw const FormatException('Invalid product record');
        }
        if (ids.add('${record['id']}')) products.add(record);
      }
      final last = envelope is Map
          ? envelope['last_page'] ??
                (envelope['meta'] is Map ? envelope['meta']['last_page'] : null)
          : null;
      if (last is! num || page >= last || records.isEmpty) break;
      page++;
    }
    return products;
  }

  Future<List<Map<String, dynamic>>> getWarehouses() async {
    dynamic body;
    try {
      final response = await _dio.get(
        '/warehouses',
        queryParameters: {
          'status': 'active',
          'per_page': 1000,
          'sort_by': 'name',
        },
      );
      body = response.data;
    } on DioException catch (error) {
      // Metis grants some order entry roles orders.create without warehouse-view.
      // Product catalog options use product-view (already needed by this app)
      // and expose the same active, state-scoped warehouse choices.
      if (error.response?.statusCode != 403) rethrow;
      final response = await _dio.get(
        '/products',
        queryParameters: {'summary': 1},
      );
      body = response.data;
      if (body is Map && body['options'] is Map) {
        body = (body['options'] as Map)['warehouses'];
      } else {
        body = null;
      }
    }
    dynamic data = body;
    if (data is Map) data = data['data'] ?? data['warehouses'];
    if (data is Map) {
      data = data['data'] ?? data['warehouses'] ?? data['results'];
    }
    if (data is! List) {
      throw const FormatException('Warehouse response did not contain a list');
    }
    return data
        .whereType<Map>()
        .map((warehouse) => Map<String, dynamic>.from(warehouse))
        .where(
          (warehouse) =>
              warehouse['status'] == null ||
              warehouse['status'].toString().toLowerCase() == 'active',
        )
        .toList();
  }

  Future<Map<String, dynamic>> getDashboardForPeriod(
    String period, {
    String? from,
    String? to,
  }) async {
    final response = await orderWorkspaceRequest(
      '/dashboard',
      query: {'filter': period, 'from': ?from, 'to': ?to},
    );
    return Map<String, dynamic>.from(response as Map);
  }

  Future<Map<String, dynamic>> getDashboardData() async {
    final response = await _dio.get('/dashboard');
    if (response.data is! Map) {
      throw const FormatException('Unexpected dashboard response');
    }
    return Map<String, dynamic>.from(response.data);
  }

  Future<List<dynamic>> searchCustomers(String query) async {
    final response = await _dio.get(
      '/customers',
      queryParameters: {'search': query, 'per_page': 20},
    );
    final body = response.data;
    if (body is List) return body;
    if (body is! Map) {
      throw const FormatException('Unexpected customer search response');
    }

    dynamic data = body['data'] ?? body['customers'] ?? body;
    if (data is Map) {
      data = data['data'] ?? data['customers'] ?? data['results'];
    }
    if (data == null) return [];
    if (data is List) return data;
    throw const FormatException(
      'Customer search response did not contain a customer list',
    );
  }

  Future<Map<String, dynamic>?> getCustomer(int customerId) async {
    try {
      final response = await _dio.get('/customers/$customerId');
      dynamic record = response.data;
      for (var depth = 0; depth < 4 && record is Map; depth++) {
        if (record['customer'] is Map) {
          record = record['customer'];
        } else if (record['data'] is Map) {
          record = record['data'];
        } else {
          break;
        }
      }
      if (record is! Map) return null;

      final customer = Map<String, dynamic>.from(record);
      if (customer['addresses'] is! List) {
        final relation =
            customer['customer_addresses'] ??
            customer['customerAddresses'] ??
            customer['shipping_addresses'] ??
            customer['shippingAddresses'] ??
            customer['address'];
        if (relation is List) {
          customer['addresses'] = relation;
        } else if (relation is Map) {
          customer['addresses'] = [relation];
        }
      }
      return customer;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> createCustomer(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.post('/customers', data: data);
      return response.data['customer'] ??
          response.data['data'] ??
          response.data;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>> updateCustomer(
    int customerId,
    Map<String, dynamic> data,
  ) async {
    final response = await _dio.put('/customers/$customerId', data: data);
    final body = response.data;
    if (body == null) return <String, dynamic>{};
    if (body is! Map) {
      throw const FormatException('Unexpected customer update response');
    }
    final customer = body['customer'] ?? body['data'] ?? body;
    if (customer is Map && customer['data'] is Map) {
      return Map<String, dynamic>.from(customer['data']);
    }
    if (customer is Map) return Map<String, dynamic>.from(customer);
    throw const FormatException(
      'Customer update response did not include a record',
    );
  }

  Future<bool> createCustomerAddress(
    int customerId,
    Map<String, dynamic> data,
  ) async {
    return await createCustomerAddressRecord(customerId, data) != null;
  }

  Future<Map<String, dynamic>?> createCustomerAddressRecord(
    int customerId,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.post(
        '/customers/$customerId/addresses',
        data: data,
      );
      dynamic record = response.data;
      if (record is Map) record = record['data'] ?? record['address'] ?? record;
      if (record is Map) return Map<String, dynamic>.from(record);
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> updateCustomerAddress(
    int customerId,
    int addressId,
    Map<String, dynamic> data,
  ) async {
    try {
      await _dio.put('/customers/$customerId/addresses/$addressId', data: data);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> searchVillages(String query) async {
    try {
      final response = await _dio.get(
        '/villages/search',
        queryParameters: {'q': query},
      );
      return List<Map<String, dynamic>>.from(response.data['data'] ?? []);
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>> getOrders({
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get(
      '/orders',
      queryParameters: queryParameters,
    );
    final body = response.data;
    if (body is! Map) {
      throw const FormatException('Unexpected orders response');
    }
    return Map<String, dynamic>.from(body);
  }

  Future<bool> changeOrderStatus(
    String orderId,
    String action, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _dio.post('/orders/$orderId/$action', data: data);
      if (response.data is Map && response.data['success'] == false) {
        throw ApiActionException(
          '${response.data['error'] ?? response.data['message'] ?? 'Order update rejected.'}',
        );
      }
      return true;
    } on DioException catch (error) {
      final body = error.response?.data;
      if (body is Map) {
        final errors = body['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          throw ApiActionException(
            first is List && first.isNotEmpty ? '${first.first}' : '$first',
          );
        }
        throw ApiActionException(
          '${body['error'] ?? body['message'] ?? 'Order update rejected.'}',
        );
      }
      throw const ApiActionException(
        'Could not update this order. Check your connection and retry.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getShippingServices() async {
    final records = <Map<String, dynamic>>[];
    var page = 1;
    while (true) {
      final response = await _dio.get(
        '/shipping/services',
        queryParameters: {'per_page': 100, 'page': page},
      );
      final body = response.data;
      if (body is! Map || body['data'] is! List) {
        throw const FormatException('Invalid carrier options');
      }
      records.addAll(
        (body['data'] as List)
            .whereType<Map>()
            .map((s) => Map<String, dynamic>.from(s))
            .where((s) => s['is_active'] != false && s['is_active'] != 0),
      );
      if (page >= ((body['last_page'] as num?)?.toInt() ?? 1)) break;
      page++;
    }
    return records;
  }

  Future<Map<String, dynamic>> _workspace(
    String endpoint,
    Map<String, dynamic> query,
  ) async {
    final response = await _dio.get(endpoint, queryParameters: query);
    if (response.data is! Map) {
      throw const FormatException('Invalid workspace response');
    }
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> getStockWorkspace({
    int page = 1,
    String search = '',
    String level = '',
  }) => _workspace('/inventory/stocks', {
    'page': page,
    'per_page': 25,
    if (search.isNotEmpty) 'search': search,
    if (level.isNotEmpty) 'stock_level': level,
  });
  Future<Map<String, dynamic>> getPurchaseOrders({
    int page = 1,
    String search = '',
    String status = '',
  }) => _workspace('/procurement/purchase-orders', {
    'page': page,
    if (search.isNotEmpty) 'search': search,
    if (status.isNotEmpty) 'status': status,
  });
  Future<Map<String, dynamic>> getAnalyticsWorkspace({
    String period = 'last30',
  }) => _workspace('/analytics/data', {'period': period});
  Future<void> reviewPurchaseOrder(
    String id,
    String decision, {
    String reason = '',
  }) async {
    if (!['approve', 'reject'].contains(decision)) {
      throw ArgumentError('Invalid review decision');
    }
    await _dio.post(
      '/procurement/purchase-orders/$id/$decision',
      data: decision == 'reject' ? {'rejection_reason': reason} : null,
    );
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/auth/me');
    if (response.data is! Map) {
      throw const FormatException('Invalid identity response');
    }
    return Map<String, dynamic>.from(response.data);
  }

  Future<List<Map<String, dynamic>>> getTripOptions() async {
    final response = await _dio.get('/trips/options');
    final body = response.data;
    if (body is! Map || body['data'] is! List) {
      throw const FormatException('Invalid trip options response');
    }
    _canSelectTripCustomers = body['can_select_customers'] == true;
    return (body['data'] as List).map((item) {
      if (item is! Map ||
          item['id'] == null ||
          item['name'] is! String ||
          !['purpose', 'vehicle'].contains(item['kind'])) {
        throw const FormatException('Invalid trip option');
      }
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  Future<Map<String, dynamic>> getTripCustomers({
    int page = 1,
    String search = '',
    String type = '',
  }) => _workspace('/trips/customers', {
    'page': page,
    if (search.isNotEmpty) 'search': search,
    if (type.isNotEmpty) 'type': type,
  });
  Future<void> updateTripVisit(
    String trip,
    String visit,
    Map<String, dynamic> data,
  ) async {
    await _dio.patch('/trips/$trip/visits/$visit', data: data);
  }

  Future<void> uploadTripPhoto(
    String trip,
    Map<String, dynamic> fields,
    List<int> bytes,
    String name,
  ) async {
    await _dio.post(
      '/trips/$trip/photos',
      data: FormData.fromMap({
        ...fields,
        'photo': MultipartFile.fromBytes(bytes, filename: name),
      }),
    );
  }

  Future<Map<String, dynamic>> startTrip(
    Map<String, dynamic> fields,
    List<int> photo,
    String filename,
  ) async {
    final payload = Map<String, dynamic>.from(fields);
    final customers = payload.remove('customer_ids') as List? ?? [];
    final form = FormData.fromMap({
      ...payload,
      'photo': MultipartFile.fromBytes(photo, filename: filename),
    });
    for (final id in customers) {
      form.fields.add(MapEntry('customer_ids[]', '$id'));
    }
    final response = await _dio.post('/trips', data: form);
    if (response.data is! Map || response.data['data'] is! Map) {
      throw const FormatException('Invalid trip creation response');
    }
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<String> getTripMapHtml(String id) async {
    final response = await _dio.get<String>(
      '/trips/$id/mobile-map',
      options: Options(responseType: ResponseType.plain),
    );
    final html = response.data;
    if (html == null || !html.contains('initTripMap')) {
      throw const FormatException('Invalid trip map response');
    }
    return html;
  }

  Future<Map<String, dynamic>> getTripLogs(String id, {int page = 1}) async {
    final response = await _dio.get(
      '/trips/$id/logs',
      queryParameters: {'page': page},
    );
    if (response.data is! Map || response.data['data'] is! List) {
      throw const FormatException('Invalid trip logs');
    }
    return Map<String, dynamic>.from(response.data);
  }

  Future<List<int>> getTripPhoto(String id, String photo) async {
    final response = await _dio.get<List<int>>(
      '/trips/$id/photos/$photo',
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data ?? [];
  }

  Future<void> uploadLocations(
    String id,
    List<Map<String, dynamic>> samples, {
    String? owner,
  }) async {
    final response = await _dio.post(
      '/trips/$id/logs',
      data: {'logs': samples},
      options: Options(extra: {'trackingOwner': owner}),
    );
    final body = response.data;
    if (body is! Map ||
        body['accepted'] is! num ||
        body['duplicates'] is! num ||
        body['accepted'] + body['duplicates'] != samples.length) {
      throw const FormatException('Incomplete log acknowledgement');
    }
  }

  Future<void> uploadLocation(String id, Map<String, dynamic> sample) async {
    await _dio.post(
      '/trips/$id/logs',
      data: {
        'logs': [sample],
      },
    );
  }

  /// Independent of register filters and pagination; scoped to the signed-in user.
  Future<String?> getActiveTripId() async {
    final response = await _dio.get('/trips/active');
    final result = response.data;
    if (result is! Map || !result.containsKey('data')) {
      throw const FormatException('Invalid active trip response');
    }
    final trip = result['data'];
    if (trip == null) return null;
    if (trip is! Map || trip['id'] == null || '${trip['id']}'.isEmpty) {
      throw const FormatException('Invalid active trip response');
    }
    return '${trip['id']}';
  }

  Future<Map<String, dynamic>> getTrips({
    int page = 1,
    String? status,
    String? approvalStatus,
    String? search,
    String? from,
    String? to,
  }) async {
    final response = await _dio.get(
      '/trips',
      queryParameters: {
        'page': page,
        'status': ?status,
        'approval_status': ?approvalStatus,
        'search': ?search,
        'from': ?from,
        'to': ?to,
      },
    );
    if (response.data is! Map) {
      throw const FormatException('Invalid trips response');
    }
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> getTrip(String id) async {
    final response = await _dio.get('/trips/$id');
    if (response.data is! Map) {
      throw const FormatException('Invalid trip response');
    }
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> tripAction(
    String id,
    String action,
    Map<String, dynamic> data, {
    String? owner,
  }) async {
    if (!['end', 'submit', 'review'].contains(action)) {
      throw ArgumentError('Invalid trip action');
    }
    await _dio.post(
      '/trips/$id/$action',
      data: data,
      options: Options(extra: {'trackingOwner': owner}),
    );
  }

  Future<dynamic> orderWorkspaceRequest(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
    String? method,
  }) async {
    try {
      final response = await _dio.request(
        path,
        queryParameters: query,
        data: data,
        options: Options(method: method ?? (data == null ? 'GET' : 'POST')),
      );
      if (response.data is Map && response.data['success'] == false) {
        throw ApiActionException(
          '${response.data['message'] ?? response.data['error'] ?? 'Request rejected'}',
        );
      }
      return response.data;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map) {
        final errors = body['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final value = errors.values.first;
          throw ApiActionException(value is List ? value.join(' ') : '$value');
        }
        throw ApiActionException(
          '${body['message'] ?? body['error'] ?? 'Request failed'}',
        );
      }
      throw const ApiActionException(
        'Could not connect to the server. Please retry.',
      );
    }
  }

  Future<Uint8List> downloadOrderFile(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _dio.request<List<int>>(
        path,
        queryParameters: query,
        data: data,
        options: Options(
          method: method,
          responseType: ResponseType.bytes,
          listFormat: ListFormat.multiCompatible,
          headers: {
            'Accept': 'application/pdf,text/csv,application/octet-stream,application/json',
          },
        ),
      );
      final contentType = response.headers.value('content-type') ?? '';
      if (contentType.contains('json') ||
          contentType.contains('text/html') ||
          response.data == null ||
          response.data!.isEmpty) {
        throw const ApiActionException(
          'The server did not return a downloadable document.',
        );
      }
      return Uint8List.fromList(response.data!);
    } on DioException catch (error) {
      dynamic body = error.response?.data;
      if (body is List<int>) {
        try {
          body = jsonDecode(utf8.decode(body));
        } catch (_) {}
      }
      throw ApiActionException(
        body is Map
            ? '${body['message'] ?? body['error'] ?? 'Download rejected'}'
            : 'Could not download this file. Retry.',
      );
    }
  }

  Future<Map<String, dynamic>> importOrderCsv(
    String type,
    Uint8List bytes,
    String filename, {
    required bool preview,
  }) async {
    if (!['deliver', 'return'].contains(type)) {
      throw ArgumentError('Invalid import');
    }
    try {
      final response = await _dio.post(
        '/orders/import-$type',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: filename),
          if (preview) 'preview': '1',
        }),
      );
      final body = response.data;
      if (body is! Map) {
        throw const ApiActionException('Unexpected import response.');
      }
      if (body['error'] != null || body['success'] == false) {
        throw ApiActionException('${body['error'] ?? body['message']}');
      }
      return Map<String, dynamic>.from(body);
    } on DioException catch (error) {
      final body = error.response?.data;
      throw ApiActionException(
        body is Map
            ? '${body['error'] ?? body['message'] ?? body['errors'] ?? 'Import rejected'}'
            : 'Could not upload this file. Retry.',
      );
    }
  }

  Future<Map<String, dynamic>> getOrderCreateOptions(int customerId) async {
    final response = await orderWorkspaceRequest(
      '/orders/create-options',
      query: {'customer_id': customerId},
    );
    return Map<String, dynamic>.from(response as Map);
  }

  Future<List<dynamic>> searchOrderCustomers(String phone) async {
    final response = await _dio.get(
      '/customers/search-by-phone',
      queryParameters: {'phone': phone},
    );
    final body = Map<String, dynamic>.from(response.data as Map);
    if (body['found'] != true) return [];
    final uri = Uri.parse(body['redirect'].toString());
    final id = int.tryParse(uri.queryParameters['customer_id'] ?? '');
    if (id == null) {
      throw const FormatException('Customer search returned no customer ID');
    }
    final options = await getOrderCreateOptions(id);
    return options['initialCustomer'] is Map
        ? [options['initialCustomer']]
        : [];
  }

  Future<Map<String, dynamic>> placeOrder(
    Map<String, dynamic> orderData,
  ) async {
    try {
      final response = await _dio.post('/orders', data: orderData);
      final body = response.data;
      if (body is Map) {
        if (body['success'] == false) {
          throw StateError(body['message']?.toString() ?? 'Order was rejected');
        }
        return Map<String, dynamic>.from(body);
      }
      throw const FormatException('Unexpected order response');
    } on DioException catch (error) {
      final body = error.response?.data;
      if (body is Map) {
        final errors = body['errors'];
        if (errors is Map) {
          final firstError = errors.values
              .expand((value) => value is List ? value : [value])
              .firstWhere((value) => value != null, orElse: () => null);
          if (firstError != null) throw StateError(firstError.toString());
        }
        final message = body['message']?.toString();
        if (message != null && message.isNotEmpty) throw StateError(message);
      }
      throw StateError(error.message ?? 'Could not connect to the server');
    }
  }

  Future<Map<String, dynamic>> previewOrder(
    Map<String, dynamic> orderData,
  ) async {
    try {
      final response = await _dio.post('/orders/preview', data: orderData);
      final body = response.data;
      if (body is! Map || body['quote'] is! Map) {
        throw const FormatException('Unexpected order preview response');
      }
      return Map<String, dynamic>.from(body['quote'] as Map);
    } on DioException catch (error) {
      final body = error.response?.data;
      if (body is Map) {
        final errors = body['errors'];
        if (errors is Map) {
          final firstError = errors.values
              .expand((value) => value is List ? value : [value])
              .firstWhere((value) => value != null, orElse: () => null);
          if (firstError != null) throw StateError(firstError.toString());
        }
        final message = body['message']?.toString();
        if (message != null && message.isNotEmpty) throw StateError(message);
      }
      throw StateError(error.message ?? 'Could not preview this order');
    }
  }
}
