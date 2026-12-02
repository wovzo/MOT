import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NetworkClient {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String resolveBaseUrl() {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/') ? _envBaseUrl : '$_envBaseUrl/';
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000/api/';
    }
    return 'http://localhost:5000/api/';
  }

  static String resolveHubBaseUrl() {
    final apiBase = resolveBaseUrl();
    if (apiBase.endsWith('/api/')) {
      return apiBase.substring(0, apiBase.length - 4);
    }
    if (apiBase.endsWith('/api')) {
      return apiBase.substring(0, apiBase.length - 3);
    }
    return apiBase;
  }

  final Dio _dio;

  NetworkClient()
      : _dio = Dio(BaseOptions(
          baseUrl: resolveBaseUrl(),
          connectTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('jwt_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
    ));
  }

  Dio get dio => _dio;
}
