import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:team_ar/core/network/api_endpoints.dart';
import 'package:team_ar/core/network/session_auto_refresh_service.dart';
import 'package:team_ar/core/network/session_expiry_handler.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';

/// Returns `true` for unauthenticated auth/health endpoints where stale
/// Bearer tokens must never be sent or trigger session-expiry logout.
bool isPublicAuthPath(String path) {
  final normalized = path.toLowerCase();
  return normalized.contains(ApiEndPoints.login.toLowerCase()) ||
      normalized.contains(ApiEndPoints.register.toLowerCase()) ||
      normalized.contains(ApiEndPoints.isReleased.toLowerCase()) ||
      normalized.contains('forgetpassword');
}

/// Injects the persisted Bearer token into authenticated outgoing requests.
class AuthTokenInterceptor extends Interceptor {
  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (isPublicAuthPath(options.path)) {
      options.headers.remove('Authorization');
      handler.next(options);
      return;
    }
    final token = await SharedPreferencesHelper.getString(AppConstants.token);
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Retries idempotent `GET`/`HEAD` requests and credential-verify `Login` POST
/// requests on transient network/server glitches (timeouts, connection errors,
/// TLS hiccups, or HTTP 500/502/503/504/408).
///
/// Client errors (400/401/403/404/422) and mutating POSTs (Register/Payment)
/// are never retried.
class TransientRetryInterceptor extends Interceptor {
  TransientRetryInterceptor(
    this._dio, {
    this.maxRetries = 2,
    this.baseDelay = const Duration(milliseconds: 700),
  });

  final Dio _dio;
  final int maxRetries;
  final Duration baseDelay;

  static const _retryCountKey = '_retry_count';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final method = options.method.toUpperCase();
    final isIdempotent = method == 'GET' || method == 'HEAD';
    final isLoginRetryable = method == 'POST' &&
        options.path.toLowerCase().contains(ApiEndPoints.login.toLowerCase());
    final currentAttempt = (options.extra[_retryCountKey] as int?) ?? 0;

    if ((!isIdempotent && !isLoginRetryable) ||
        currentAttempt >= maxRetries ||
        !_shouldRetry(err)) {
      handler.next(err);
      return;
    }

    final nextAttempt = currentAttempt + 1;
    options.extra[_retryCountKey] = nextAttempt;

    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.connectionError) {
      options.headers['Connection'] = 'close';
    }

    final delay = Duration(
      milliseconds: baseDelay.inMilliseconds * nextAttempt,
    );
    log(
      'TransientRetryInterceptor: retry $nextAttempt/$maxRetries for ${options.path} after ${delay.inMilliseconds}ms (${err.type})',
    );
    await Future<void>.delayed(delay);

    try {
      final response = await _dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryErr) {
      handler.next(retryErr);
    }
  }

  static bool _shouldRetry(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return true;
      case DioExceptionType.unknown:
        final inner = err.error;
        return inner is SocketException ||
            inner is HandshakeException ||
            inner is TlsException ||
            inner is HttpException ||
            inner is TimeoutException;
      case DioExceptionType.badResponse:
        final status = err.response?.statusCode;
        return status == 408 ||
            status == 500 ||
            status == 502 ||
            status == 503 ||
            status == 504;
      case DioExceptionType.cancel:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.badCertificate:
        return false;
    }
  }
}

/// Intercepts HTTP 401 responses from the Team-AR backend, attempts silent
/// token renewal via [onRefreshToken] once, and triggers [SessionExpiryHandler]
/// only if renewal fails or is unavailable.
class AuthSessionInterceptor extends Interceptor {
  AuthSessionInterceptor({
    required this.clearInMemoryToken,
    this.dio,
    this.onRefreshToken,
    this.onRefreshSession,
  });

  final VoidCallback clearInMemoryToken;
  final Dio? dio;
  final Future<String?> Function()? onRefreshToken;
  final Future<RefreshResult> Function()? onRefreshSession;

  static const _authRetriedKey = '_auth_retried';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401 && _isSessionProtectedRequest(err)) {
      bool shouldTriggerLogout = true;

      if (dio != null &&
          (onRefreshSession != null || onRefreshToken != null) &&
          err.requestOptions.extra[_authRetriedKey] != true) {
        String? freshToken;
        if (onRefreshSession != null) {
          final result = await onRefreshSession!();
          freshToken = result.token;
          if (result.networkError && !result.invalidCredentials) {
            shouldTriggerLogout = false;
          }
        } else {
          freshToken = await onRefreshToken!();
        }

        if (freshToken != null && freshToken.isNotEmpty) {
          err.requestOptions.extra[_authRetriedKey] = true;
          err.requestOptions.headers['Authorization'] = 'Bearer $freshToken';
          try {
            final response = await dio!.fetch<dynamic>(err.requestOptions);
            handler.resolve(response);
            return;
          } on DioException catch (retryErr) {
            if (retryErr.response?.statusCode != 401) {
              handler.next(retryErr);
              return;
            }
          }
        }
      }

      if (shouldTriggerLogout) {
        await SessionExpiryHandler.handleUnauthorized(
          clearInMemoryToken: clearInMemoryToken,
        );
      }
    }
    handler.next(err);
  }

  static bool _isSessionProtectedRequest(DioException err) {
    final uri = err.requestOptions.uri.toString().toLowerCase();
    final isBackendHost = uri.contains('ahmedramadangym.premiumasp.net');
    if (!isBackendHost) return false;

    return !isPublicAuthPath(err.requestOptions.path);
  }
}
