import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class TokenStorage {
  static const _key = 'basaer_reader_token';
  final FlutterSecureStorage _storage;

  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  Future<String?> read() => _storage.read(key: _key);
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  Future<void> clear() => _storage.delete(key: _key);
}

class ApiClient {
  final Dio dio;
  final TokenStorage tokenStorage;

  ApiClient({required this.dio, required this.tokenStorage});

  static ApiClient create() {
    final storage = TokenStorage();
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 25),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await storage.read();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );

    return ApiClient(dio: dio, tokenStorage: storage);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final res = await dio.get(path, queryParameters: _cleanQuery(query));
      return res.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> post(String path, {Object? data}) async {
    try {
      final res = await dio.post(path, data: data);
      return res.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> put(String path, {Object? data}) async {
    try {
      final res = await dio.put(path, data: data);
      return res.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<dynamic> delete(String path, {Object? data}) async {
    try {
      final res = await dio.delete(path, data: data);
      return res.data;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Map<String, dynamic>? _cleanQuery(Map<String, dynamic>? q) {
    if (q == null) return null;
    final out = <String, dynamic>{};
    q.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) out[k] = v;
    });
    return out.isEmpty ? null : out;
  }

  ApiException _mapError(DioException e) {
    final status = e.response?.statusCode ?? 0;
    if (status == 0) {
      return const ApiException(
        0,
        'تعذّر الاتصال بالسيرفر. تأكد من اتصالك بالإنترنت.',
      );
    }
    final data = e.response?.data;
    if (data is Map && data['message'] is String && (data['message'] as String).isNotEmpty) {
      return ApiException(status, data['message'] as String);
    }
    if (status == 404) return const ApiException(404, 'المحتوى غير موجود.');
    if (status == 401) return const ApiException(401, 'يلزم تسجيل الدخول للمتابعة.');
    if (status == 429) return const ApiException(429, 'محاولات كثيرة، يرجى الانتظار قليلًا.');
    return ApiException(status, 'حدث خطأ غير متوقع من السيرفر، حاول مرة أخرى.');
  }
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient.create());
