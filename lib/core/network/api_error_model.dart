import 'dart:developer';

import 'package:easy_localization/easy_localization.dart';
import 'package:team_ar/core/utils/app_local_keys.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

/// Structured error model returned across repositories and cubits.
class ApiErrorModel {
  final String? message;
  final int? statusCode;
  // errors can be a List<dynamic>, Map<String, dynamic>, or String depending on the endpoint
  final dynamic errors;

  ApiErrorModel({this.message, this.statusCode, this.errors});

  factory ApiErrorModel.fromJson(Map<String, dynamic> json) {
    return ApiErrorModel(
      message: json['message'] as String?,
      statusCode: (json['statusCode'] as num?)?.toInt(),
      errors: json['errors'],
    );
  }

  Map<String, dynamic> toJson() => {
        'message': message,
        'statusCode': statusCode,
        'errors': errors,
      };

  static String _safeUnexpectedMessage() {
    final translated = AppLocalKeys.unexpectedError.tr();
    if (translated.isEmpty || translated == AppLocalKeys.unexpectedError) {
      return safeTr(
        'errors.unexpectedServer',
        fallback: 'حدث خطأ غير متوقع من الخادم',
      );
    }
    return translated;
  }

  /// Resolves a user-facing error message from [errors], [message], or [statusCode].
  String? getErrorsMessage() {
    log('errors: $errors , message: $message, statusCode: $statusCode');

    if (errors is List) {
      final list = errors as List;
      if (list.isNotEmpty) {
        final msg = list
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .join('\n');
        if (msg.isNotEmpty) {
          log('errorMessages (list): $msg');
          return msg;
        }
      }
    }

    if (errors is Map) {
      final map = errors as Map;
      if (map.isNotEmpty) {
        final errorMessages = map.entries.map((entry) {
          final val = entry.value;
          if (val is List) return val.join('\n');
          return val.toString();
        }).join('\n');
        log('errorMessages (map): $errorMessages');
        if (errorMessages == 'Internal Server Error') {
          return _safeUnexpectedMessage();
        }
        return errorMessages;
      }
    }

    if (errors is String && (errors as String).trim().isNotEmpty) {
      return (errors as String).trim();
    }

    if (message?.toLowerCase().trim() == 'internal server error') {
      return _safeUnexpectedMessage();
    }

    if (message != null && message!.trim().isNotEmpty) {
      return message;
    }

    if (statusCode == 401) {
      return safeTr(
        'errors.sessionExpired',
        fallback: 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مرة أخرى',
      );
    }

    return null;
  }
}
