import 'dart:developer';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

/// Closed-loop Self-Learning Flywheel service:
/// 1) Extracts O(N) Personal Plate & Portion Memory from trainee history.
/// 2) Builds physics-validated delta payloads (AI prediction vs human calibration).
/// 3) Submits feedback to atomic PostgreSQL Median/Coach consensus RPC.
class FoodAiLearningService {
  static final RegExp _hamzaRe = RegExp(r'[أإآ]');
  static final RegExp _diacriticsRe = RegExp(r'[\u064B-\u065F\u0670]');
  static final RegExp _nonWordRe = RegExp(r'[^\u0600-\u06FFa-z0-9\s]');
  static final RegExp _multiSpaceRe = RegExp(r'\s+');

  final SupabaseClient Function() _clientProvider;

  const FoodAiLearningService(this._clientProvider);

  static String normalizeFoodKey(String raw) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(_diacriticsRe, '')
        .replaceAll(_hamzaRe, 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(_nonWordRe, ' ')
        .replaceAll(_multiSpaceRe, ' ')
        .trim();
    return cleaned.length > 64 ? cleaned.substring(0, 64).trim() : cleaned;
  }

  static bool isCoachRole(String? role) => const {
        'admin',
        'adimn',
        'administrator',
        'trainer',
      }.contains((role ?? '').trim().toLowerCase());

  static bool isValidPhysicsSample({
    required double grams,
    required double kcalPer100g,
    required double proteinPer100g,
    required double carbsPer100g,
    required double fatsPer100g,
  }) {
    if (grams <= 0 || grams > 5000) return false;
    if (kcalPer100g < 0 || kcalPer100g > 920) return false;
    if (proteinPer100g < 0 || carbsPer100g < 0 || fatsPer100g < 0) return false;
    return (proteinPer100g + carbsPer100g + fatsPer100g) <= 105.0;
  }

  /// O(N) extraction of recurring or user-calibrated dishes/cups for prompt memory.
  static List<Map<String, dynamic>> extractPersonalPortionPriors(
    List<FoodScanResult> history, {
    int maxItems = 8,
  }) {
    if (history.isEmpty) return const [];
    final accByKey = <String, _PortionAcc>{};

    for (final scan in history) {
      if (!scan.isFood) continue;
      final trusted = scan.isCalibratedByUser ||
          scan.userConfirmedAccurate ||
          scan.isCoachVerifiedPrior ||
          scan.adoptedAsMealId != null ||
          scan.sourceType.isZeroAi;

      if (scan.items.isNotEmpty && scan.scanMode == ScanMode.plate) {
        for (final item in scan.items) {
          if (item.estimatedGrams <= 5) continue;
          final key = normalizeFoodKey(item.nameAr);
          if (key.length < 3) continue;
          accByKey
              .putIfAbsent(key, () => _PortionAcc(key, item.nameAr))
              .add(item.estimatedGrams, item.calories, trusted);
        }
      } else {
        final grams = scan.isWaterOrDrink && scan.waterMl > 0
            ? scan.waterMl
            : scan.estimatedWeightGrams;
        if (grams <= 5) continue;
        final key = normalizeFoodKey(scan.mealNameAr);
        if (key.length < 3) continue;
        accByKey
            .putIfAbsent(key, () => _PortionAcc(key, scan.mealNameAr))
            .add(grams, scan.totalCalories, trusted);
      }
    }

    final qualified = accByKey.values
        .where((a) => a.trustedCount >= 1 || a.count >= 2)
        .toList()
      ..sort((a, b) => b.rankScore.compareTo(a.rankScore));

    return qualified
        .take(maxItems)
        .map((a) => {
              'food_key': a.key,
              'name_ar': a.displayNameAr,
              'grams': a.avgGrams.round(),
              'kcal': a.avgKcal.round(),
              'count': a.count,
            })
        .toList();
  }

  static Map<String, dynamic>? buildLearningPayload({
    required FoodScanResult originalAi,
    required FoodScanResult calibrated,
    required String traineeId,
    String? actorRole,
    required String eventType,
    PlateSizeHint plateSizeHint = PlateSizeHint.medium,
    String? localeOverride,
    bool consentForDataset = false,
  }) {
    // Explicit opt-in consent gate: never build or submit dataset feedback unless consented.
    if (!consentForDataset || !calibrated.isFood) return null;

    // O(1) lookup map of original AI item predictions by normalized key
    final origByKey = <String, ScannedFoodItem>{};
    for (final item in originalAi.items) {
      final k = normalizeFoodKey(item.nameAr);
      if (k.length >= 2) origByKey.putIfAbsent(k, () => item);
    }

    final events = <Map<String, dynamic>>[];
    if (calibrated.items.isNotEmpty) {
      for (final item in calibrated.items) {
        final g = item.estimatedGrams;
        if (g <= 0) continue;
        final key = normalizeFoodKey(item.nameAr);
        if (key.length < 2) continue;
        final kcal100 = (item.calories * 100.0) / g;
        final p100 = (item.proteinG * 100.0) / g;
        final c100 = (item.carbsG * 100.0) / g;
        final f100 = (item.fatsG * 100.0) / g;
        if (!isValidPhysicsSample(
          grams: g,
          kcalPer100g: kcal100,
          proteinPer100g: p100,
          carbsPer100g: c100,
          fatsPer100g: f100,
        )) {
          continue;
        }
        final aiItem = origByKey[key];
        events.add({
          'food_key': key,
          'display_name_ar': item.nameAr,
          'display_name_en': item.nameEn,
          'ai_grams': round1(aiItem?.estimatedGrams ?? g),
          'corrected_grams': round1(g),
          'kcal_per_100g': round1(kcal100),
          'protein_per_100g': round1(p100),
          'carbs_per_100g': round1(c100),
          'fats_per_100g': round1(f100),
        });
      }
    } else {
      final g = calibrated.waterMl > 0
          ? calibrated.waterMl
          : calibrated.estimatedWeightGrams;
      final origG = originalAi.waterMl > 0
          ? originalAi.waterMl
          : originalAi.estimatedWeightGrams;
      final key = normalizeFoodKey(calibrated.mealNameAr);
      if (g > 0 && key.length >= 2) {
        final kcal100 = (calibrated.totalCalories * 100.0) / g;
        final p100 = (calibrated.proteinG * 100.0) / g;
        final c100 = (calibrated.carbsG * 100.0) / g;
        final f100 = (calibrated.fatsG * 100.0) / g;
        if (isValidPhysicsSample(
          grams: g,
          kcalPer100g: kcal100,
          proteinPer100g: p100,
          carbsPer100g: c100,
          fatsPer100g: f100,
        )) {
          events.add({
            'food_key': key,
            'display_name_ar': calibrated.mealNameAr,
            'display_name_en': calibrated.mealNameEn,
            'ai_grams': round1(origG > 0 ? origG : g),
            'corrected_grams': round1(g),
            'kcal_per_100g': round1(kcal100),
            'protein_per_100g': round1(p100),
            'carbs_per_100g': round1(c100),
            'fats_per_100g': round1(f100),
          });
        }
      }
    }

    if (events.isEmpty) return null;

    final role = (actorRole ?? 'trainee').trim().toLowerCase();
    final locale = localeOverride ?? (isArabicLocale() ? 'ar' : 'en');
    final hash = calibrated.imageHash;
    final cacheKey = (hash != null && hash.length >= 16)
        ? '${hash}_${calibrated.scanMode.apiValue}_${calibrated.scanMode == ScanMode.plate ? plateSizeHint.apiValue : 'std'}_$locale'
        : null;

    return {
      'scan_id': calibrated.id,
      'trainee_id': traineeId.trim().isEmpty ? 'guest' : traineeId.trim(),
      'actor_role': role.isEmpty ? 'trainee' : role,
      'event_type': eventType,
      'scan_mode': calibrated.scanMode.apiValue,
      'consent_for_dataset': true,
      if (calibrated.modelUsed != null) 'model_used': calibrated.modelUsed,
      if (calibrated.providerUsed != null)
        'provider_used': calibrated.providerUsed,
      if (hash != null) 'image_hash': hash,
      if (cacheKey != null) 'cache_key': cacheKey,
      if (isCoachRole(role) && cacheKey != null)
        'healed_response_json': calibrated.toJson()..remove('image_path'),
      'events': events,
    };
  }

  Future<bool> submitFeedback({
    required FoodScanResult originalAi,
    required FoodScanResult calibrated,
    required String traineeId,
    String? actorRole,
    required String eventType,
    PlateSizeHint plateSizeHint = PlateSizeHint.medium,
    bool consentForDataset = false,
  }) async {
    if (!consentForDataset) return false;
    final payload = buildLearningPayload(
      originalAi: originalAi,
      calibrated: calibrated,
      traineeId: traineeId,
      actorRole: actorRole,
      eventType: eventType,
      plateSizeHint: plateSizeHint,
      consentForDataset: consentForDataset,
    );
    if (payload == null) return false;

    try {
      await _clientProvider()
          .rpc('record_food_learning_feedback', params: {'p_payload': payload})
          .timeout(const Duration(seconds: 7));
      return true;
    } catch (_) {
      try {
        final token =
            (await SharedPreferencesHelper.getString(AppConstants.token))
                    ?.trim() ??
                '';
        final res = await _clientProvider()
            .functions
            .invoke(
              'analyze-food',
              headers: token.isNotEmpty ? {'x-app-token': token} : const {},
              body: {'action': 'feedback', 'payload': payload},
            )
            .timeout(const Duration(seconds: 8));
        return res.status == 200;
      } catch (e) {
        log('FoodAiLearningService.submitFeedback skipped: $e');
        return false;
      }
    }
  }
}

class _PortionAcc {
  final String key;
  final String displayNameAr;
  double sumGrams = 0;
  double sumKcal = 0;
  int count = 0;
  int trustedCount = 0;

  _PortionAcc(this.key, this.displayNameAr);

  void add(double grams, double kcal, bool trusted) {
    final weight = trusted ? 2 : 1;
    sumGrams += grams * weight;
    sumKcal += kcal * weight;
    count += 1;
    if (trusted) trustedCount += 1;
  }

  int get _totalWeight => (count - trustedCount) + (trustedCount * 2);
  double get avgGrams => _totalWeight > 0 ? sumGrams / _totalWeight : 0;
  double get avgKcal => _totalWeight > 0 ? sumKcal / _totalWeight : 0;
  int get rankScore => trustedCount * 3 + count;
}
