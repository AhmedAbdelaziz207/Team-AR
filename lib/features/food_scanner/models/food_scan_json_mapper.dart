import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

/// Encapsulates JSON and Supabase row serialization for [FoodScanResult].
/// Enforces single-source-of-truth reconciliation on parse so legacy V1/V2 rows
/// without per-ingredient micros always satisfy `sum(items) + appliedAdj == totals`.
class FoodScanJsonMapper {
  FoodScanJsonMapper._();

  static FoodScanResult fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    final parsedItemsRaw = rawItems
        .whereType<Map>()
        .map((i) => ScannedFoodItem.fromJson(Map<String, dynamic>.from(i)))
        .toList();

    final rawAdjustments = json['quick_adjustments'] as List? ?? const [];
    final parsedAdjustments = rawAdjustments
        .whereType<Map>()
        .map(
          (a) =>
              QuickCalibrationAdjustment.fromJson(Map<String, dynamic>.from(a)),
        )
        .toList();

    final parsedDate =
        DateTime.tryParse(json['scanned_at']?.toString() ?? '') ??
            DateTime.now();
    final score = ((json['health_score'] as num?)?.toInt() ?? 7).clamp(1, 10);
    final mode = ScanMode.fromString(json['scan_mode']?.toString());
    final isCacheHit = json['cache_hit'] == true;
    final rawSource = json['source_type']?.toString();
    final resolvedSource = isCacheHit
        ? ScanSourceType.cacheHit
        : (rawSource != null && rawSource.isNotEmpty)
            ? ScanSourceType.fromString(rawSource)
            : switch (mode) {
                ScanMode.label => ScanSourceType.aiLabel,
                ScanMode.water => ScanSourceType.aiWater,
                ScanMode.plate => ScanSourceType.aiPlate,
              };

    final drinkType = DrinkType.fromString(json['drink_type']?.toString());
    final rawHydration = toDoubleOrZero(json['hydration_factor']);
    final hydrationFactor = rawHydration > 0 && rawHydration <= 1.0
        ? rawHydration
        : (drinkType?.defaultHydrationFactor ?? 1.0);

    final mealSatFat = toDoubleOrZero(json['saturated_fat_g']);
    final mealFiber = toDoubleOrZero(json['fiber_g']);
    final mealSugar = toDoubleOrZero(json['sugar_g']);
    final mealSodium = toDoubleOrZero(json['sodium_mg']);

    final rawConfidence =
        ((json['confidence_score'] as num?)?.toInt() ?? 85).clamp(1, 100);
    final normalizedItems = _reconcileLegacyItems(
      items: parsedItemsRaw,
      mealSatFat: mealSatFat,
      mealFiber: mealFiber,
      mealSugar: mealSugar,
      mealSodium: mealSodium,
      fallbackConfidence: rawConfidence,
      sourceType: resolvedSource,
    );

    final base = FoodScanResult(
      id: json['id']?.toString().isNotEmpty == true
          ? json['id'].toString()
          : 'scan_${parsedDate.microsecondsSinceEpoch}',
      isFood: json['is_food'] is bool ? json['is_food'] as bool : true,
      scanMode: mode,
      sourceType: resolvedSource,
      containerSizeHint:
          ContainerSizeHint.fromString(json['container_size_hint']?.toString()),
      mealNameAr: json['meal_name_ar']?.toString() ??
          safeTr('foodScanner.defaultMealName', fallback: 'وجبة غذائية'),
      mealNameEn: json['meal_name_en']?.toString() ?? 'Meal',
      cookingMethodAr: json['cooking_method_ar']?.toString() ?? '',
      estimatedWeightGrams: toDoubleOrZero(json['estimated_weight_grams']),
      weightMinGrams: json['weight_min_grams'] != null
          ? toDoubleOrZero(json['weight_min_grams'])
          : null,
      weightMaxGrams: json['weight_max_grams'] != null
          ? toDoubleOrZero(json['weight_max_grams'])
          : null,
      waterMl: toDoubleOrZero(json['water_ml']),
      hydrationFactor: hydrationFactor,
      drinkType: drinkType,
      containerLabelAr: json['container_label_ar']?.toString() ?? '',
      fillLevelPct: ((json['fill_level_pct'] as num?)?.toInt() ?? 0).clamp(0, 100),
      totalCalories: toDoubleOrZero(json['total_calories']),
      caloriesMin: json['calories_min'] != null
          ? toDoubleOrZero(json['calories_min'])
          : null,
      caloriesMax: json['calories_max'] != null
          ? toDoubleOrZero(json['calories_max'])
          : null,
      proteinG: toDoubleOrZero(json['protein_g']),
      carbsG: toDoubleOrZero(json['carbs_g']),
      fatsG: toDoubleOrZero(json['fats_g']),
      saturatedFatG: mealSatFat,
      fiberG: mealFiber,
      sugarG: mealSugar,
      sodiumMg: mealSodium,
      healthScore: score,
      confidenceScore: rawConfidence,
      glycemicLoad: GlycemicLoadLevel.fromString(
        json['glycemic_load']?.toString(),
      ),
      processingLevel: ProcessingLevel.fromString(
        json['processing_level']?.toString(),
      ),
      healthVerdict: HealthVerdict.fromString(
        json['health_verdict']?.toString(),
        fallbackScore: score,
      ),
      verdictTitleAr: json['verdict_title_ar']?.toString() ?? '',
      verdictSummaryAr: json['verdict_summary_ar']?.toString() ?? '',
      prosAr: _toStringList(json['pros_ar']),
      consAr: _toStringList(json['cons_ar']),
      howToImproveAr: json['how_to_improve_ar']?.toString() ?? '',
      allergyWarnings: _toStringList(json['allergy_warnings']),
      planAlignmentNoteAr: json['plan_alignment_note_ar']?.toString() ?? '',
      swapSuggestionAr: json['swap_suggestion_ar']?.toString() ?? '',
      coachTipAr: json['coach_tip_ar']?.toString() ?? '',
      quickAdjustments: parsedAdjustments,
      items: normalizedItems,
      planMatchStatus: PlanMatchStatus.fromString(
        json['plan_match_status']?.toString(),
      ),
      matchedMealLabel: _nullableStr(json['matched_meal_label']),
      adoptedAsMealId: _nullableStr(json['adopted_as_meal_id']),
      adoptedAsMealLabel: _nullableStr(json['adopted_as_meal_label']),
      imageHash: _nullableStr(json['image_hash']),
      barcode: _nullableStr(json['barcode']),
      modelUsed: _nullableStr(json['model_used']),
      providerUsed: _nullableStr(json['provider_used']),
      learnedCalibrationApplied: json['learned_calibration_applied'] == true,
      userConfirmedAccurate: json['user_confirmed_accurate'] == true,
      isCoachVerifiedPrior: json['is_coach_verified_prior'] == true,
      isCalibratedByUser: json['is_calibrated_by_user'] == true,
      isCacheHit: isCacheHit,
      isSynced: json['is_synced'] == true,
      scannedAt: parsedDate,
      imagePath: json['image_path']?.toString(),
    );

    // Derive totals strictly from components whenever items exist.
    return normalizedItems.isNotEmpty ? base.withRecomputedTotals() : base;
  }

  /// Distributes legacy meal-level micros proportionally ONCE at parse time
  /// if incoming items have zero micros, ensuring `sum(items) == meal totals`.
  static List<ScannedFoodItem> _reconcileLegacyItems({
    required List<ScannedFoodItem> items,
    required double mealSatFat,
    required double mealFiber,
    required double mealSugar,
    required double mealSodium,
    required int fallbackConfidence,
    required ScanSourceType sourceType,
  }) {
    if (items.isEmpty) return const [];

    final hasSat = items.any((i) => i.saturatedFatG > 0);
    final hasFib = items.any((i) => i.fiberG > 0);
    final hasSug = items.any((i) => i.sugarG > 0);
    final hasSod = items.any((i) => i.sodiumMg > 0);

    final satDist = (!hasSat && mealSatFat > 0)
        ? _allocate(mealSatFat, items.map((e) => e.fatsG).toList())
        : null;
    final fibDist = (!hasFib && mealFiber > 0)
        ? _allocate(mealFiber, items.map((e) => e.carbsG).toList())
        : null;
    final sugDist = (!hasSug && mealSugar > 0)
        ? _allocate(mealSugar, items.map((e) => e.carbsG).toList())
        : null;
    final sodDist = (!hasSod && mealSodium > 0)
        ? _allocate(mealSodium, items.map((e) => e.estimatedGrams).toList())
        : null;

    final isExactSource = sourceType == ScanSourceType.barcode ||
        sourceType == ScanSourceType.verifiedDb ||
        sourceType == ScanSourceType.waterQuick;

    return List<ScannedFoodItem>.generate(items.length, (idx) {
      final item = items[idx];
      final conf = isExactSource
          ? (sourceType == ScanSourceType.barcode ||
                  sourceType == ScanSourceType.waterQuick
              ? 100
              : 98)
          : (item.confidencePct > 0 ? item.confidencePct : fallbackConfidence);
      final reason = item.confidenceReasonAr.isNotEmpty
          ? item.confidenceReasonAr
          : isExactSource
              ? (sourceType == ScanSourceType.barcode
                  ? 'باركود موثّق من بطاقة المصنّع'
                  : sourceType == ScanSourceType.waterQuick
                      ? 'حجم محدّد يدوياً'
                      : 'قيمة مرجعية من قاعدة الأطعمة الموثّقة')
              : '';
      return item.copyWith(
        saturatedFatG: satDist != null ? satDist[idx] : item.saturatedFatG,
        fiberG: fibDist != null ? fibDist[idx] : item.fiberG,
        sugarG: sugDist != null ? sugDist[idx] : item.sugarG,
        sodiumMg: sodDist != null ? sodDist[idx] : item.sodiumMg,
        confidencePct: conf,
        confidenceReasonAr: reason,
      );
    });
  }

  static List<double> _allocate(double total, List<double> weights) {
    final sumW = weights.fold<double>(0, (s, w) => s + (w > 0 ? w : 0));
    final out = <double>[];
    double used = 0;
    int maxIdx = 0;
    for (int i = 0; i < weights.length; i++) {
      final w = sumW > 0 ? (weights[i] > 0 ? weights[i] : 0) / sumW : 1 / weights.length;
      if (weights[i] > weights[maxIdx]) maxIdx = i;
      final share = round1(total * w);
      out.add(share);
      used += share;
    }
    final residual = round1(total - used);
    if (residual != 0 && out.isNotEmpty) {
      out[maxIdx] = nonNeg1(out[maxIdx] + residual);
    }
    return out;
  }

  static FoodScanResult fromSupabaseRow(Map<String, dynamic> row) {
    final payload = row['payload_json'] is Map
        ? Map<String, dynamic>.from(row['payload_json'] as Map)
        : <String, dynamic>{};

    final merged = <String, dynamic>{
      ...payload,
      'id': row['id'] ?? payload['id'],
      'scanned_at': row['scanned_at'] ?? payload['scanned_at'],
      'scan_mode': row['scan_mode'] ?? payload['scan_mode'],
      'source_type': row['source_type'] ?? payload['source_type'],
      'meal_name_ar': row['meal_name_ar'] ?? payload['meal_name_ar'],
      'meal_name_en': row['meal_name_en'] ?? payload['meal_name_en'],
      'estimated_weight_grams':
          row['estimated_weight_grams'] ?? payload['estimated_weight_grams'],
      'water_ml': row['water_ml'] ?? payload['water_ml'],
      'hydration_factor': row['hydration_factor'] ?? payload['hydration_factor'],
      'drink_type': row['drink_type'] ?? payload['drink_type'],
      'image_hash': row['image_hash'] ?? payload['image_hash'],
      'barcode': row['barcode'] ?? payload['barcode'],
      'total_calories': row['total_calories'] ?? payload['total_calories'],
      'protein_g': row['protein_g'] ?? payload['protein_g'],
      'carbs_g': row['carbs_g'] ?? payload['carbs_g'],
      'fats_g': row['fats_g'] ?? payload['fats_g'],
      'saturated_fat_g': row['saturated_fat_g'] ?? payload['saturated_fat_g'],
      'fiber_g': row['fiber_g'] ?? payload['fiber_g'],
      'sugar_g': row['sugar_g'] ?? payload['sugar_g'],
      'sodium_mg': row['sodium_mg'] ?? payload['sodium_mg'],
      'health_score': row['health_score'] ?? payload['health_score'],
      'confidence_score':
          row['confidence_score'] ?? payload['confidence_score'],
      'health_verdict': row['health_verdict'] ?? payload['health_verdict'],
      'plan_match_status':
          row['plan_match_status'] ?? payload['plan_match_status'],
      'matched_meal_label':
          row['matched_meal_label'] ?? payload['matched_meal_label'],
      'adopted_as_meal_id':
          row['adopted_as_meal_id'] ?? payload['adopted_as_meal_id'],
      'adopted_as_meal_label':
          row['adopted_as_meal_label'] ?? payload['adopted_as_meal_label'],
      'allergy_warnings':
          row['allergy_warnings'] ?? payload['allergy_warnings'],
      'is_synced': true,
    };

    return fromJson(merged);
  }

  static Map<String, dynamic> toJson(FoodScanResult s) => {
        'id': s.id,
        'is_food': s.isFood,
        'scan_mode': s.scanMode.apiValue,
        'source_type': s.sourceType.apiValue,
        'container_size_hint': s.containerSizeHint.apiValue,
        'meal_name_ar': s.mealNameAr,
        'meal_name_en': s.mealNameEn,
        'cooking_method_ar': s.cookingMethodAr,
        'estimated_weight_grams': s.estimatedWeightGrams,
        'weight_min_grams': s.effectiveWeightMinGrams,
        'weight_max_grams': s.effectiveWeightMaxGrams,
        'water_ml': s.waterMl,
        'hydration_factor': s.hydrationFactor,
        if (s.drinkType != null) 'drink_type': s.drinkType!.apiValue,
        if (s.containerLabelAr.isNotEmpty)
          'container_label_ar': s.containerLabelAr,
        'fill_level_pct': s.fillLevelPct,
        'total_calories': s.totalCalories,
        'calories_min': s.effectiveCaloriesMin,
        'calories_max': s.effectiveCaloriesMax,
        'protein_g': s.proteinG,
        'carbs_g': s.carbsG,
        'fats_g': s.fatsG,
        'saturated_fat_g': s.saturatedFatG,
        'fiber_g': s.fiberG,
        'sugar_g': s.sugarG,
        'sodium_mg': s.sodiumMg,
        'health_score': s.healthScore,
        'confidence_score': s.confidenceScore,
        'glycemic_load': s.glycemicLoad.name,
        'processing_level': s.processingLevel.apiValue,
        'health_verdict': s.healthVerdict.name,
        'verdict_title_ar': s.verdictTitleAr,
        'verdict_summary_ar': s.verdictSummaryAr,
        'pros_ar': s.prosAr,
        'cons_ar': s.consAr,
        'how_to_improve_ar': s.howToImproveAr,
        'allergy_warnings': s.allergyWarnings,
        'plan_alignment_note_ar': s.planAlignmentNoteAr,
        'swap_suggestion_ar': s.swapSuggestionAr,
        'coach_tip_ar': s.coachTipAr,
        'quick_adjustments': s.quickAdjustments.map((e) => e.toJson()).toList(),
        'items': s.items.map((e) => e.toJson()).toList(),
        'plan_match_status': s.planMatchStatus.dbValue,
        if (s.matchedMealLabel != null)
          'matched_meal_label': s.matchedMealLabel,
        if (s.adoptedAsMealId != null) 'adopted_as_meal_id': s.adoptedAsMealId,
        if (s.adoptedAsMealLabel != null)
          'adopted_as_meal_label': s.adoptedAsMealLabel,
        if (s.imageHash != null) 'image_hash': s.imageHash,
        if (s.barcode != null) 'barcode': s.barcode,
        if (s.modelUsed != null) 'model_used': s.modelUsed,
        if (s.providerUsed != null) 'provider_used': s.providerUsed,
        'learned_calibration_applied': s.learnedCalibrationApplied,
        'user_confirmed_accurate': s.userConfirmedAccurate,
        'is_coach_verified_prior': s.isCoachVerifiedPrior,
        'is_calibrated_by_user': s.isCalibratedByUser,
        'cache_hit': s.isCacheHit,
        'is_synced': s.isSynced,
        'scanned_at': s.scannedAt.toIso8601String(),
        if (s.imagePath != null) 'image_path': s.imagePath,
      };

  static Map<String, dynamic> toSupabaseUpsert(
    FoodScanResult s,
    String traineeId,
  ) {
    final dateKey = formatLocalDateKey(s.scannedAt);
    final payload = toJson(s)..remove('image_path');

    return {
      'id': s.id,
      'trainee_id': traineeId,
      'scanned_at': s.scannedAt.toUtc().toIso8601String(),
      'date_key': dateKey,
      'scan_mode': s.scanMode.apiValue,
      'source_type': s.sourceType.apiValue,
      'meal_name_ar': s.mealNameAr,
      'meal_name_en': s.mealNameEn,
      'estimated_weight_grams': s.estimatedWeightGrams,
      'water_ml': s.waterMl,
      'hydration_factor': s.hydrationFactor,
      'drink_type': s.drinkType?.apiValue,
      'image_hash': s.imageHash,
      'barcode': s.barcode,
      'total_calories': s.totalCalories,
      'protein_g': s.proteinG,
      'carbs_g': s.carbsG,
      'fats_g': s.fatsG,
      'saturated_fat_g': s.saturatedFatG,
      'fiber_g': s.fiberG,
      'sugar_g': s.sugarG,
      'sodium_mg': s.sodiumMg,
      'health_score': s.healthScore,
      'confidence_score': s.confidenceScore,
      'health_verdict': s.healthVerdict.name,
      'plan_match_status': s.planMatchStatus.dbValue,
      'matched_meal_label': s.matchedMealLabel,
      'adopted_as_meal_id': s.adoptedAsMealId,
      'adopted_as_meal_label': s.adoptedAsMealLabel,
      'allergy_warnings': s.allergyWarnings,
      'payload_json': payload,
    };
  }

  static String? _nullableStr(Object? v) {
    final str = v?.toString().trim();
    return (str == null || str.isEmpty) ? null : str;
  }

  static List<String> _toStringList(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }
}
