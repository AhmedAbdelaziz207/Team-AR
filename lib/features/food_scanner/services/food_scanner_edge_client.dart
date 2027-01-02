import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/image_quality_precheck_service.dart';

class FoodScannerException implements Exception {
  final String message;
  final bool isQuotaExceeded;
  final AiScanQuotaInfo? quota;

  const FoodScannerException(
    this.message, {
    this.isQuotaExceeded = false,
    this.quota,
  });

  @override
  String toString() => message;
}

class FoodAnalyzeResponse {
  final FoodScanResult result;
  final AiScanQuotaInfo? quota;

  const FoodAnalyzeResponse({required this.result, this.quota});
}

/// Encapsulates `analyze-food` Edge Function calls, adaptive image pre-checks,
/// SHA-256 deduplication headers, and typed error / quota translation.
class FoodScannerEdgeClient {
  final SupabaseClient Function() _clientProvider;

  FoodScannerEdgeClient(this._clientProvider);

  Future<Map<String, String>> _authHeaders() async {
    final token =
        (await SharedPreferencesHelper.getString(AppConstants.token))?.trim() ??
            '';
    return token.isNotEmpty ? {'x-app-token': token} : const {};
  }

  Future<AiScanQuotaInfo?> fetchDailyQuota({
    required String traineeId,
    String? role,
  }) async {
    if (traineeId.trim().isEmpty) return null;
    try {
      final headers = await _authHeaders();
      final response = await _clientProvider()
          .functions
          .invoke(
            'analyze-food',
            headers: headers,
            body: {
              'action': 'quota',
              'traineeId': traineeId,
              if (role != null && role.isNotEmpty) 'traineeRole': role,
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.status != 200 || response.data == null) return null;
      final map = _decodeResponseMap(response.data);
      if (map['quota'] is Map) {
        return AiScanQuotaInfo.fromJson(
          Map<String, dynamic>.from(map['quota'] as Map),
        );
      }
      return null;
    } catch (e) {
      log('FoodScannerEdgeClient.fetchDailyQuota fallback: $e');
      return null;
    }
  }

  Future<FoodAnalyzeResponse> analyzeImage(
    File imageFile, {
    required ScanMode scanMode,
    required PlateSizeHint plateSizeHint,
    ContainerSizeHint containerSizeHint = ContainerSizeHint.mediumPlate,
    String? userNote,
    TraineeDietContext? traineeContext,
  }) async {
    final PreparedScanImage prepared;
    try {
      prepared = await ImageQualityPrecheckService.prepareForUpload(
        imageFile,
        scanMode: scanMode,
      );
    } on ImageQualityException catch (e) {
      throw FoodScannerException(e.message);
    }

    final cleanNote = userNote?.trim() ?? '';

    try {
      final headers = await _authHeaders();
      final response = await _clientProvider()
          .functions
          .invoke(
            'analyze-food',
            headers: headers,
            body: {
              'imageBase64': prepared.base64Data,
              'imageHash': prepared.sha256Hash,
              'mimeType': 'image/jpeg',
              'locale': isArabicLocale() ? 'ar' : 'en',
              'scanMode': scanMode.apiValue,
              if (scanMode == ScanMode.plate) ...{
                'plateSizeHint': plateSizeHint.apiValue,
                'containerSizeHint': containerSizeHint.apiValue,
              },
              if (cleanNote.isNotEmpty) 'userNote': cleanNote,
              if (traineeContext != null) ...{
                'traineeId': traineeContext.traineeId,
                if (traineeContext.role != null)
                  'traineeRole': traineeContext.role,
                'traineeContext': traineeContext.toEdgeFunctionJson(),
              },
            },
          )
          .timeout(const Duration(seconds: 50));

      final map = _decodeResponseMap(response.data);
      final quota = map['quota'] is Map
          ? AiScanQuotaInfo.fromJson(
              Map<String, dynamic>.from(map['quota'] as Map),
            )
          : null;

      if (response.status == 429 &&
          map['error_code'] == 'DAILY_QUOTA_EXCEEDED') {
        throw FoodScannerException(
          map['error']?.toString() ?? _defaultQuotaMsg(),
          isQuotaExceeded: true,
          quota: quota,
        );
      }

      if (response.status != 200) {
        throw FoodScannerException(
          safeTr(
            'foodScanner.serverAnalyzeFailed',
            fallback: 'تعذر تحليل الوجبة من الخادم، يرجى المحاولة مرة أخرى',
          ),
        );
      }

      final parsed = FoodScanResult.fromJson(map).copyWith(
        scanMode: scanMode,
        imageHash: prepared.sha256Hash,
        imagePath: imageFile.path,
        scannedAt: DateTime.now(),
      );

      if (!parsed.isFood) {
        throw FoodScannerException(
          parsed.coachTipAr.isNotEmpty
              ? parsed.coachTipAr
              : safeTr(
                  'foodScanner.notFoodDetected',
                  fallback:
                      'لم يتم التعرف على طعام أو مشروب في الصورة، يرجى التصوير بوضوح',
                ),
        );
      }

      return FoodAnalyzeResponse(result: parsed, quota: quota);
    } on FoodScannerException {
      rethrow;
    } on TimeoutException {
      throw FoodScannerException(
        safeTr(
          'foodScanner.analyzeTimeout',
          fallback:
              'استغرق تحليل الصورة وقتاً طويلاً، يرجى التأكد من الإنترنت والمحاولة مجدداً',
        ),
      );
    } on SocketException {
      throw FoodScannerException(
        safeTr(
          'foodScanner.noInternetAnalyze',
          fallback: 'لا يوجد اتصال بالإنترنت لتحليل الصورة',
        ),
      );
    } on FunctionException catch (e) {
      log('analyze-food FunctionException (${e.status}): ${e.details}');
      throw _mapFunctionException(e);
    } catch (e) {
      log('FoodScannerEdgeClient.analyzeImage error: $e');
      throw FoodScannerException(
        safeTr(
          'foodScanner.analyzeGenericError',
          fallback: 'حدث خطأ أثناء تحليل الوجبة، يرجى المحاولة مرة أخرى',
        ),
      );
    }
  }

  static FoodScannerException _mapFunctionException(FunctionException e) {
    if (e.status == 429) {
      final detailMap = e.details is Map
          ? Map<String, dynamic>.from(e.details as Map)
          : const <String, dynamic>{};
      final isQuota = detailMap['error_code'] == 'DAILY_QUOTA_EXCEEDED';
      final quota = detailMap['quota'] is Map
          ? AiScanQuotaInfo.fromJson(
              Map<String, dynamic>.from(detailMap['quota'] as Map),
            )
          : null;
      return FoodScannerException(
        detailMap['error']?.toString() ?? _defaultQuotaMsg(),
        isQuotaExceeded: isQuota,
        quota: quota,
      );
    }
    if (e.status == 404) {
      return FoodScannerException(
        safeTr(
          'foodScanner.functionNotDeployed',
          fallback: 'خدمة تحليل الطعام غير مفعّلة على الخادم بعد (analyze-food)',
        ),
      );
    }
    if (e.status == 500) {
      return FoodScannerException(
        safeTr(
          'foodScanner.missingAiKey',
          fallback: 'خدمة التحليل غير متاحة مؤقتاً، يرجى المحاولة لاحقاً',
        ),
      );
    }
    return FoodScannerException(
      safeTr(
        'foodScanner.analyzeUnavailable',
        fallback: 'تعذر تحليل الصورة حالياً، يرجى المحاولة بعد قليل',
      ),
    );
  }

  static String _defaultQuotaMsg() => safeTr(
        'foodScanner.dailyQuotaReached',
        fallback:
            'تم الوصول للحد اليومي للتحليل الذكي. استخدم الباركود أو البحث السريع أو أزرار المياه مجاناً!',
      );

  static Map<String, dynamic> _decodeResponseMap(Object? rawData) {
    if (rawData == null) return const {};
    if (rawData is String) {
      final decoded = jsonDecode(rawData);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
    }
    if (rawData is Map) return Map<String, dynamic>.from(rawData);
    return const {};
  }
}
