import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:team_ar/core/network/api_error_model.dart';

import '../utils/app_local_keys.dart';
import '../utils/safe_tr.dart';

/// Translates Dio, HTTP, socket, and parsing errors into [ApiErrorModel]
/// while always preserving HTTP status codes when available.
class ApiErrorHandler {
  static String _safeTr(String key, String fallback) {
    try {
      final translated = tr(key);
      if (translated.isEmpty || translated == key) {
        return fallback;
      }
      return translated;
    } catch (_) {
      return fallback;
    }
  }

  /// Converts any thrown [error] into a structured [ApiErrorModel].
  static ApiErrorModel handle(dynamic error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.cancel:
          return ApiErrorModel(
            message: _safeTr(AppLocalKeys.requestCancelled, 'تم إلغاء الطلب'),
          );
        case DioExceptionType.connectionTimeout:
          return ApiErrorModel(
            message: _safeTr(
              AppLocalKeys.connectionTimeout,
              'تعذر الاتصال بالخادم، يرجى التحقق من الإنترنت والمحاولة مرة أخرى',
            ),
          );
        case DioExceptionType.sendTimeout:
          return ApiErrorModel(
            message: _safeTr(
              AppLocalKeys.sendTimeout,
              'انتهى وقت إرسال البيانات إلى الخادم',
            ),
          );
        case DioExceptionType.receiveTimeout:
          return ApiErrorModel(
            message: _safeTr(
              AppLocalKeys.receiveTimeout,
              'استغرق الخادم وقتاً طويلاً للرد، يرجى المحاولة مرة أخرى',
            ),
          );
        case DioExceptionType.badCertificate:
          return ApiErrorModel(
            message: _safeTr(
              AppLocalKeys.badCertificate,
              'تعذر التحقق من شهادة الأمان للخادم',
            ),
          );
        case DioExceptionType.badResponse:
          return handleError(error.response);
        case DioExceptionType.connectionError:
          return ApiErrorModel(
            message: _safeTr(
              AppLocalKeys.connectionError,
              'خطأ في الاتصال بالإنترنت أو الخادم',
            ),
          );
        case DioExceptionType.unknown:
          return _handleUnknownDioError(error);
      }
    }

    if (error is SocketException) {
      return ApiErrorModel(
        message: _safeTr(
          AppLocalKeys.connectionError,
          'تعذر الاتصال بالإنترنت أو الخادم',
        ),
      );
    }

    if (error is HandshakeException || error is TlsException) {
      return ApiErrorModel(
        message:
            safeTr(
              'errors.tlsFailed',
              fallback:
                  'تعذر تأمين الاتصال بالخادم (TLS)، يرجى التحقق من الشبكة والمحاولة مرة أخرى',
            ),
      );
    }

    if (error is TimeoutException) {
      return ApiErrorModel(
        message: _safeTr(
          AppLocalKeys.connectionTimeout,
          'انتهت مهلة الاتصال بالخادم، يرجى المحاولة مرة أخرى',
        ),
      );
    }

    if (error is FormatException || error is TypeError) {
      log('ApiErrorHandler parsing error: $error');
      return ApiErrorModel(
        message: safeTr(
          'errors.parseError',
          fallback: 'تعذر قراءة بيانات الخادم بشكل سليم، يرجى المحاولة لاحقاً',
        ),
      );
    }

    log('ApiErrorHandler unexpected non-Dio error: $error');
    return ApiErrorModel(
      message: _safeTr(AppLocalKeys.unexpectedError, 'خطأ غير متوقع من الخادم'),
    );
  }

  static ApiErrorModel _handleUnknownDioError(DioException error) {
    final underlying = error.error;
    if (underlying is SocketException) {
      return ApiErrorModel(
        message: _safeTr(
          AppLocalKeys.connectionError,
          'تعذر الاتصال بالإنترنت أو الخادم',
        ),
      );
    }
    if (underlying is HandshakeException || underlying is TlsException) {
      return ApiErrorModel(
        message:
            safeTr(
              'errors.tlsFailed',
              fallback:
                  'تعذر تأمين الاتصال بالخادم (TLS)، يرجى التحقق من الشبكة والمحاولة مرة أخرى',
            ),
      );
    }
    if (underlying is TimeoutException) {
      return ApiErrorModel(
        message: _safeTr(
          AppLocalKeys.connectionTimeout,
          'انتهت مهلة الاتصال بالخادم، يرجى المحاولة مرة أخرى',
        ),
      );
    }
    if (error.response != null) {
      return handleError(error.response);
    }
    return ApiErrorModel(
      message: _safeTr(
        AppLocalKeys.connectionError,
        'تعذر الاتصال بالخادم، يرجى التحقق من الشبكة والمحاولة مرة أخرى',
      ),
    );
  }

  /// Parses an HTTP [response] into [ApiErrorModel], safely handling empty
  /// bodies, HTML error pages, ASP.NET ProblemDetails, and JSON maps.
  static ApiErrorModel handleError(Response? response) {
    if (response == null) {
      return ApiErrorModel(
        message: _safeTr(
          AppLocalKeys.connectionError,
          safeTr(
            'errors.noResponse',
            fallback: 'تعذر استلام استجابة من الخادم',
          ),
        ),
      );
    }

    final int? statusCode = response.statusCode;
    final Map<String, dynamic>? data = _extractMap(response.data);

    if (data != null) {
      final rawMessage =
          data['message'] ?? data['Message'] ?? data['detail'] ?? data['title'];
      final parsedStatusCode = (data['statusCode'] as num?)?.toInt() ??
          (data['status'] as num?)?.toInt() ??
          statusCode;
      final rawErrors = data['errors'] ?? data['Errors'];

      final messageStr = rawMessage?.toString().trim();
      final resolvedMessage = (messageStr != null &&
              messageStr.isNotEmpty &&
              messageStr.toLowerCase() != 'internal server error')
          ? messageStr
          : _defaultMessageForStatus(parsedStatusCode);

      return ApiErrorModel(
        message: resolvedMessage,
        statusCode: parsedStatusCode,
        errors: rawErrors,
      );
    }

    return ApiErrorModel(
      message: _defaultMessageForStatus(statusCode),
      statusCode: statusCode,
    );
  }

  static Map<String, dynamic>? _extractMap(dynamic rawData) {
    if (rawData is Map<String, dynamic>) {
      return rawData;
    }
    if (rawData is Map) {
      return Map<String, dynamic>.from(rawData);
    }
    if (rawData is String) {
      final trimmed = rawData.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map<String, dynamic>) return decoded;
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  static String _defaultMessageForStatus(int? statusCode) {
    switch (statusCode) {
      case 400:
        return _safeTr(AppLocalKeys.badRequest, 'طلب غير صالح');
      case 401:
        return safeTr(
          'errors.sessionExpired',
          fallback: 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مرة أخرى',
        );
      case 403:
        return safeTr(
          'errors.forbidden',
          fallback: 'ليس لديك صلاحية للوصول إلى هذه البيانات',
        );
      case 404:
        return safeTr(
          'errors.notFound',
          fallback: 'البيانات المطلوبة غير موجودة على الخادم',
        );
      case 408:
        return safeTr(
          'errors.requestTimeout',
          fallback: 'انتهت مهلة الطلب مع الخادم، يرجى المحاولة مرة أخرى',
        );
      case 429:
        return safeTr(
          'errors.tooManyRequests',
          fallback: 'طلبات كثيرة متتالية، يرجى الانتظار قليلاً ثم المحاولة',
        );
      case 500:
      case 502:
      case 503:
      case 504:
        return safeTr(
        'errors.serverTempError',
        fallback:
            'الخادم يواجه ضغطاً أو عطلاً مؤقتاً ($statusCode)، يرجى المحاولة بعد قليل',
        args: ['$statusCode'],
      );
      default:
        return _safeTr(
          AppLocalKeys.badResponse,
          'استجابة غير صالحة من الخادم',
        );
    }
  }
}
