import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:team_ar/core/network/network_interceptors.dart';
import 'package:team_ar/core/network/session_auto_refresh_service.dart';

class DioFactory {
  /// private constructor as I don't want to allow creating an instance of this class
  DioFactory._();

  static Dio? dio;

  static Future<Dio> getDio() async {
    const Duration connectTimeout = Duration(seconds: 30);
    const Duration sendTimeout = Duration(seconds: 35);
    const Duration receiveTimeout = Duration(seconds: 45);

    if (dio == null) {
      dio = Dio();
      dio!
        ..options.connectTimeout = connectTimeout
        ..options.sendTimeout = sendTimeout
        ..options.receiveTimeout = receiveTimeout
        ..httpClientAdapter = IOHttpClientAdapter(
          createHttpClient: () {
            final client = HttpClient();
            client.connectionTimeout = connectTimeout;
            client.idleTimeout = const Duration(seconds: 10);
            return client;
          },
        )
        ..options.headers = {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        };
      _addTokenInterceptor();
      _addRetryInterceptor();
      _addAuthSessionInterceptor();
      _addLoggerInterceptor();
    }

    return dio!;
  }

  /// Called right after login to also set the token in memory for immediate use.
  static void setTokenIntoHeaderAfterLogin(String token) {
    dio?.options.headers['Authorization'] = 'Bearer $token';
  }

  /// Clears any cached Authorization header from the shared [Dio] instance.
  static void clearTokenHeader() {
    dio?.options.headers.remove('Authorization');
  }

  /// Interceptor that injects the latest token from SharedPreferences
  /// before every request. This ensures multipart and all other requests
  /// always carry the correct Authorization header.
  static void _addTokenInterceptor() {
    dio?.interceptors.add(AuthTokenInterceptor());
  }

  static void _addRetryInterceptor() {
    if (dio == null) return;
    dio!.interceptors.add(TransientRetryInterceptor(dio!));
  }

  static void _addAuthSessionInterceptor() {
    if (dio == null) return;
    dio!.interceptors.add(
      AuthSessionInterceptor(
        clearInMemoryToken: clearTokenHeader,
        dio: dio!,
        onRefreshSession: () => SessionAutoRefreshService.refreshSession(),
      ),
    );
  }

  static void _addLoggerInterceptor() {
    if (!kDebugMode) return;
    dio?.interceptors.add(
      PrettyDioLogger(
        requestBody: true,
        requestHeader: true,
        responseHeader: true,
      ),
    );
  }
}
