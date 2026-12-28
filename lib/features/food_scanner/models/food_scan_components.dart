import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_hydration_models.dart';
import 'package:team_ar/features/food_scanner/models/nutrition_format.dart';

export 'package:team_ar/features/food_scanner/models/food_scan_hydration_models.dart';

/// Represents a single identified food component inside a scanned meal.
/// Holds ALL macros, micros, weight range, and per-ingredient confidence so
/// meal totals are always derived strictly from summing components.
class ScannedFoodItem {
  final String nameAr;
  final String nameEn;
  final double estimatedGrams;
  final double? weightMinGrams;
  final double? weightMaxGrams;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final double saturatedFatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;
  final int confidencePct;
  final String confidenceReasonAr;
  final bool isUserAdjusted;

  const ScannedFoodItem({
    required this.nameAr,
    required this.nameEn,
    required this.estimatedGrams,
    this.weightMinGrams,
    this.weightMaxGrams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    this.saturatedFatG = 0,
    this.fiberG = 0,
    this.sugarG = 0,
    this.sodiumMg = 0,
    this.confidencePct = 82,
    this.confidenceReasonAr = '',
    this.isUserAdjusted = false,
  });

  IngredientConfidenceTier get confidenceTier =>
      IngredientConfidenceTier.fromPct(confidencePct);

  double get effectiveWeightMinGrams {
    if (estimatedGrams <= 0) return 0;
    if (isUserAdjusted || confidencePct >= 97) return round1(estimatedGrams);
    if (weightMinGrams != null &&
        weightMinGrams! > 0 &&
        weightMinGrams! <= estimatedGrams) {
      return round1(weightMinGrams!);
    }
    final down = switch (confidenceTier) {
      IngredientConfidenceTier.high => 0.90,
      IngredientConfidenceTier.medium => 0.85,
      IngredientConfidenceTier.low => 0.78,
    };
    return nonNeg1(estimatedGrams * down);
  }

  double get effectiveWeightMaxGrams {
    if (estimatedGrams <= 0) return 0;
    if (isUserAdjusted || confidencePct >= 97) return round1(estimatedGrams);
    if (weightMaxGrams != null &&
        weightMaxGrams! >= estimatedGrams &&
        weightMaxGrams! > 0) {
      return round1(weightMaxGrams!);
    }
    final up = switch (confidenceTier) {
      IngredientConfidenceTier.high => 1.12,
      IngredientConfidenceTier.medium => 1.20,
      IngredientConfidenceTier.low => 1.28,
    };
    return nonNeg1(estimatedGrams * up);
  }

  double get caloriesMin {
    if (estimatedGrams <= 0 || calories <= 0) return round1(calories);
    return nonNeg1(calories * (effectiveWeightMinGrams / estimatedGrams));
  }

  double get caloriesMax {
    if (estimatedGrams <= 0 || calories <= 0) return round1(calories);
    return nonNeg1(calories * (effectiveWeightMaxGrams / estimatedGrams));
  }

  String get displayConfidenceReasonAr {
    if (confidenceReasonAr.trim().isNotEmpty) return confidenceReasonAr.trim();
    if (isUserAdjusted) return 'تم ضبط الوزن يدوياً';
    return switch (confidenceTier) {
      IngredientConfidenceTier.high => 'مكوّن واضح بصرياً',
      IngredientConfidenceTier.medium => 'تقدير بصري — يُنصح بمراجعة الكمية',
      IngredientConfidenceTier.low => 'صعب القياس من الصورة — عدّل الوزن إن أمكن',
    };
  }

  String get approxWeightRangeAr => NutritionFormat.weightRange(
        estimatedGrams,
        min: effectiveWeightMinGrams,
        max: effectiveWeightMaxGrams,
        exact: isUserAdjusted || confidencePct >= 97,
      );

  ScannedFoodItem copyWith({
    String? nameAr,
    String? nameEn,
    double? estimatedGrams,
    double? weightMinGrams,
    double? weightMaxGrams,
    double? calories,
    double? proteinG,
    double? carbsG,
    double? fatsG,
    double? saturatedFatG,
    double? fiberG,
    double? sugarG,
    double? sodiumMg,
    int? confidencePct,
    String? confidenceReasonAr,
    bool? isUserAdjusted,
  }) =>
      ScannedFoodItem(
        nameAr: nameAr ?? this.nameAr,
        nameEn: nameEn ?? this.nameEn,
        estimatedGrams: estimatedGrams ?? this.estimatedGrams,
        weightMinGrams: weightMinGrams ?? this.weightMinGrams,
        weightMaxGrams: weightMaxGrams ?? this.weightMaxGrams,
        calories: calories ?? this.calories,
        proteinG: proteinG ?? this.proteinG,
        carbsG: carbsG ?? this.carbsG,
        fatsG: fatsG ?? this.fatsG,
        saturatedFatG: saturatedFatG ?? this.saturatedFatG,
        fiberG: fiberG ?? this.fiberG,
        sugarG: sugarG ?? this.sugarG,
        sodiumMg: sodiumMg ?? this.sodiumMg,
        confidencePct: confidencePct ?? this.confidencePct,
        confidenceReasonAr: confidenceReasonAr ?? this.confidenceReasonAr,
        isUserAdjusted: isUserAdjusted ?? this.isUserAdjusted,
      );

  ScannedFoodItem scaled(double factor) {
    final nextG = round1(estimatedGrams * factor);
    return ScannedFoodItem(
      nameAr: nameAr,
      nameEn: nameEn,
      estimatedGrams: nextG,
      weightMinGrams: (isUserAdjusted || confidencePct >= 97)
          ? nextG
          : round1(effectiveWeightMinGrams * factor),
      weightMaxGrams: (isUserAdjusted || confidencePct >= 97)
          ? nextG
          : round1(effectiveWeightMaxGrams * factor),
      calories: round1(calories * factor),
      proteinG: round1(proteinG * factor),
      carbsG: round1(carbsG * factor),
      fatsG: round1(fatsG * factor),
      saturatedFatG: round1(saturatedFatG * factor),
      fiberG: round1(fiberG * factor),
      sugarG: round1(sugarG * factor),
      sodiumMg: round1(sodiumMg * factor),
      confidencePct: confidencePct,
      confidenceReasonAr: confidenceReasonAr,
      isUserAdjusted: isUserAdjusted,
    );
  }

  ScannedFoodItem scaledToGrams(
    double newGrams, {
    bool markUserAdjusted = false,
  }) {
    final safeGrams = newGrams < 0 ? 0.0 : newGrams;
    final rounded = round1(safeGrams);
    if (estimatedGrams <= 0) {
      return copyWith(
        estimatedGrams: rounded,
        weightMinGrams: markUserAdjusted ? rounded : weightMinGrams,
        weightMaxGrams: markUserAdjusted ? rounded : weightMaxGrams,
        confidencePct: markUserAdjusted ? 100 : confidencePct,
        confidenceReasonAr:
            markUserAdjusted ? 'تم ضبط الوزن يدوياً' : confidenceReasonAr,
        isUserAdjusted: markUserAdjusted ? true : isUserAdjusted,
      );
    }
    return scaled(safeGrams / estimatedGrams).copyWith(
      estimatedGrams: rounded,
      weightMinGrams: markUserAdjusted ? rounded : null,
      weightMaxGrams: markUserAdjusted ? rounded : null,
      confidencePct: markUserAdjusted ? 100 : confidencePct,
      confidenceReasonAr:
          markUserAdjusted ? 'تم ضبط الوزن يدوياً' : confidenceReasonAr,
      isUserAdjusted: markUserAdjusted ? true : isUserAdjusted,
    );
  }

  factory ScannedFoodItem.fromJson(Map<String, dynamic> json) =>
      ScannedFoodItem(
        nameAr: json['name_ar']?.toString() ??
            safeTr('foodScanner.defaultItemName', fallback: 'عنصر غذائي'),
        nameEn: json['name_en']?.toString() ?? 'Food Item',
        estimatedGrams: toDoubleOrZero(json['estimated_grams']),
        weightMinGrams: json['weight_min_grams'] != null
            ? toDoubleOrZero(json['weight_min_grams'])
            : null,
        weightMaxGrams: json['weight_max_grams'] != null
            ? toDoubleOrZero(json['weight_max_grams'])
            : null,
        calories: toDoubleOrZero(json['calories']),
        proteinG: toDoubleOrZero(json['protein_g']),
        carbsG: toDoubleOrZero(json['carbs_g']),
        fatsG: toDoubleOrZero(json['fats_g']),
        saturatedFatG: toDoubleOrZero(json['saturated_fat_g']),
        fiberG: toDoubleOrZero(json['fiber_g']),
        sugarG: toDoubleOrZero(json['sugar_g']),
        sodiumMg: toDoubleOrZero(json['sodium_mg']),
        confidencePct:
            ((json['confidence_pct'] as num?)?.toInt() ?? 82).clamp(1, 100),
        confidenceReasonAr: json['confidence_reason_ar']?.toString() ?? '',
        isUserAdjusted: json['is_user_adjusted'] == true,
      );

  Map<String, dynamic> toJson() => {
        'name_ar': nameAr,
        'name_en': nameEn,
        'estimated_grams': estimatedGrams,
        'weight_min_grams': effectiveWeightMinGrams,
        'weight_max_grams': effectiveWeightMaxGrams,
        'calories': calories,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fats_g': fatsG,
        'saturated_fat_g': saturatedFatG,
        'fiber_g': fiberG,
        'sugar_g': sugarG,
        'sodium_mg': sodiumMg,
        'confidence_pct': confidencePct,
        if (confidenceReasonAr.isNotEmpty)
          'confidence_reason_ar': confidenceReasonAr,
        if (isUserAdjusted) 'is_user_adjusted': true,
      };
}

/// Toggleable calibration chip accounting for hidden oils, sauces, or cuts.
class QuickCalibrationAdjustment {
  final String id;
  final String labelAr;
  final double deltaWeightG;
  final double deltaCalories;
  final double deltaProteinG;
  final double deltaCarbsG;
  final double deltaFatsG;
  final double deltaSaturatedFatG;
  final double deltaFiberG;
  final double deltaSugarG;
  final double deltaSodiumMg;
  final bool applied;

  const QuickCalibrationAdjustment({
    required this.id,
    required this.labelAr,
    required this.deltaWeightG,
    required this.deltaCalories,
    required this.deltaProteinG,
    required this.deltaCarbsG,
    required this.deltaFatsG,
    this.deltaSaturatedFatG = 0,
    this.deltaFiberG = 0,
    this.deltaSugarG = 0,
    this.deltaSodiumMg = 0,
    this.applied = false,
  });

  QuickCalibrationAdjustment copyWith({bool? applied}) =>
      QuickCalibrationAdjustment(
        id: id,
        labelAr: labelAr,
        deltaWeightG: deltaWeightG,
        deltaCalories: deltaCalories,
        deltaProteinG: deltaProteinG,
        deltaCarbsG: deltaCarbsG,
        deltaFatsG: deltaFatsG,
        deltaSaturatedFatG: deltaSaturatedFatG,
        deltaFiberG: deltaFiberG,
        deltaSugarG: deltaSugarG,
        deltaSodiumMg: deltaSodiumMg,
        applied: applied ?? this.applied,
      );

  factory QuickCalibrationAdjustment.fromJson(Map<String, dynamic> json) =>
      QuickCalibrationAdjustment(
        id: json['id']?.toString() ?? '',
        labelAr: json['label_ar']?.toString() ?? '',
        deltaWeightG: toDoubleOrZero(json['delta_weight_g']),
        deltaCalories: toDoubleOrZero(json['delta_calories']),
        deltaProteinG: toDoubleOrZero(json['delta_protein_g']),
        deltaCarbsG: toDoubleOrZero(json['delta_carbs_g']),
        deltaFatsG: toDoubleOrZero(json['delta_fats_g']),
        deltaSaturatedFatG: toDoubleOrZero(json['delta_saturated_fat_g']),
        deltaFiberG: toDoubleOrZero(json['delta_fiber_g']),
        deltaSugarG: toDoubleOrZero(json['delta_sugar_g']),
        deltaSodiumMg: toDoubleOrZero(json['delta_sodium_mg']),
        applied: json['applied'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label_ar': labelAr,
        'delta_weight_g': deltaWeightG,
        'delta_calories': deltaCalories,
        'delta_protein_g': deltaProteinG,
        'delta_carbs_g': deltaCarbsG,
        'delta_fats_g': deltaFatsG,
        if (deltaSaturatedFatG != 0) 'delta_saturated_fat_g': deltaSaturatedFatG,
        if (deltaFiberG != 0) 'delta_fiber_g': deltaFiberG,
        if (deltaSugarG != 0) 'delta_sugar_g': deltaSugarG,
        if (deltaSodiumMg != 0) 'delta_sodium_mg': deltaSodiumMg,
        'applied': applied,
      };
}

String formatApproxWeightRangeAr(
  double grams, {
  double? minGrams,
  double? maxGrams,
  bool exactLabel = false,
}) =>
    NutritionFormat.weightRange(
      grams,
      min: minGrams,
      max: maxGrams,
      exact: exactLabel,
    );
