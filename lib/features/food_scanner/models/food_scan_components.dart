import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

/// Represents a single identified food component inside a scanned meal.
class ScannedFoodItem {
  final String nameAr;
  final String nameEn;
  final double estimatedGrams;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;

  const ScannedFoodItem({
    required this.nameAr,
    required this.nameEn,
    required this.estimatedGrams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
  });

  String get approxWeightRangeAr => formatApproxWeightRangeAr(estimatedGrams);

  ScannedFoodItem copyWith({
    String? nameAr,
    String? nameEn,
    double? estimatedGrams,
    double? calories,
    double? proteinG,
    double? carbsG,
    double? fatsG,
  }) =>
      ScannedFoodItem(
        nameAr: nameAr ?? this.nameAr,
        nameEn: nameEn ?? this.nameEn,
        estimatedGrams: estimatedGrams ?? this.estimatedGrams,
        calories: calories ?? this.calories,
        proteinG: proteinG ?? this.proteinG,
        carbsG: carbsG ?? this.carbsG,
        fatsG: fatsG ?? this.fatsG,
      );

  ScannedFoodItem scaled(double factor) => ScannedFoodItem(
        nameAr: nameAr,
        nameEn: nameEn,
        estimatedGrams: round1(estimatedGrams * factor),
        calories: round1(calories * factor),
        proteinG: round1(proteinG * factor),
        carbsG: round1(carbsG * factor),
        fatsG: round1(fatsG * factor),
      );

  ScannedFoodItem scaledToGrams(double newGrams) {
    final safeGrams = newGrams < 0 ? 0.0 : newGrams;
    if (estimatedGrams <= 0) {
      return copyWith(estimatedGrams: round1(safeGrams));
    }
    return scaled(safeGrams / estimatedGrams).copyWith(
      estimatedGrams: round1(safeGrams),
    );
  }

  factory ScannedFoodItem.fromJson(Map<String, dynamic> json) =>
      ScannedFoodItem(
        nameAr: json['name_ar']?.toString() ??
            safeTr('foodScanner.defaultItemName', fallback: 'عنصر غذائي'),
        nameEn: json['name_en']?.toString() ?? 'Food Item',
        estimatedGrams: toDoubleOrZero(json['estimated_grams']),
        calories: toDoubleOrZero(json['calories']),
        proteinG: toDoubleOrZero(json['protein_g']),
        carbsG: toDoubleOrZero(json['carbs_g']),
        fatsG: toDoubleOrZero(json['fats_g']),
      );

  Map<String, dynamic> toJson() => {
        'name_ar': nameAr,
        'name_en': nameEn,
        'estimated_grams': estimatedGrams,
        'calories': calories,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fats_g': fatsG,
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
  final bool applied;

  const QuickCalibrationAdjustment({
    required this.id,
    required this.labelAr,
    required this.deltaWeightG,
    required this.deltaCalories,
    required this.deltaProteinG,
    required this.deltaCarbsG,
    required this.deltaFatsG,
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
        'applied': applied,
      };
}

/// Per-trainee daily Vision AI fair usage status (barcode/water/db are unlimited).
class AiScanQuotaInfo {
  final int used;
  final int limit;
  final int remaining;
  final bool enforced;

  const AiScanQuotaInfo({
    this.used = 0,
    this.limit = 10,
    this.remaining = 10,
    this.enforced = true,
  });

  bool get isExhausted => enforced && remaining <= 0;

  factory AiScanQuotaInfo.fromJson(Map<String, dynamic> json) {
    final limit = (json['limit'] as num?)?.toInt() ?? 10;
    final used = (json['used'] as num?)?.toInt() ?? 0;
    final rem = (json['remaining'] as num?)?.toInt() ??
        (limit - used).clamp(0, limit);
    return AiScanQuotaInfo(
      used: used,
      limit: limit,
      remaining: rem,
      enforced: json['enforced'] != false,
    );
  }
}

/// Single water or beverage hydration record synced across Scanner & DietDashboard.
class HydrationLogEntry {
  final String id;
  final String traineeId;
  final String dateKey;
  final double waterMl;
  final double rawVolumeMl;
  final DrinkType drinkType;
  final String labelAr;
  final String sourceType;
  final double calories;
  final double sugarG;
  final DateTime loggedAt;
  final bool isSynced;

  const HydrationLogEntry({
    required this.id,
    required this.traineeId,
    required this.dateKey,
    required this.waterMl,
    required this.rawVolumeMl,
    this.drinkType = DrinkType.pureWater,
    this.labelAr = 'مياه',
    this.sourceType = 'quick_tap',
    this.calories = 0,
    this.sugarG = 0,
    required this.loggedAt,
    this.isSynced = false,
  });

  HydrationLogEntry copyWith({bool? isSynced}) => HydrationLogEntry(
        id: id,
        traineeId: traineeId,
        dateKey: dateKey,
        waterMl: waterMl,
        rawVolumeMl: rawVolumeMl,
        drinkType: drinkType,
        labelAr: labelAr,
        sourceType: sourceType,
        calories: calories,
        sugarG: sugarG,
        loggedAt: loggedAt,
        isSynced: isSynced ?? this.isSynced,
      );

  factory HydrationLogEntry.fromJson(Map<String, dynamic> json) {
    final dt = DateTime.tryParse(json['logged_at']?.toString() ?? '')?.toLocal() ??
        DateTime.now();
    return HydrationLogEntry(
      id: json['id']?.toString() ?? 'hyd_${dt.microsecondsSinceEpoch}',
      traineeId: json['trainee_id']?.toString() ?? '',
      dateKey: json['date_key']?.toString() ?? formatLocalDateKey(dt),
      waterMl: toDoubleOrZero(json['water_ml']),
      rawVolumeMl: toDoubleOrZero(json['raw_volume_ml']),
      drinkType: DrinkType.fromString(json['drink_type']?.toString()) ??
          DrinkType.pureWater,
      labelAr: json['label_ar']?.toString() ?? 'مياه',
      sourceType: json['source_type']?.toString() ?? 'quick_tap',
      calories: toDoubleOrZero(json['calories']),
      sugarG: toDoubleOrZero(json['sugar_g']),
      loggedAt: dt,
      isSynced: json['is_synced'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trainee_id': traineeId,
        'date_key': dateKey,
        'water_ml': waterMl,
        'raw_volume_ml': rawVolumeMl,
        'drink_type': drinkType.apiValue,
        'label_ar': labelAr,
        'source_type': sourceType,
        'calories': calories,
        'sugar_g': sugarG,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        'is_synced': isSynced,
      };

  Map<String, dynamic> toSupabaseUpsert() => {
        'id': id,
        'trainee_id': traineeId,
        'date_key': dateKey,
        'water_ml': waterMl,
        'raw_volume_ml': rawVolumeMl,
        'drink_type': drinkType.apiValue,
        'label_ar': labelAr,
        'source_type': sourceType,
        'calories': calories,
        'sugar_g': sugarG,
        'logged_at': loggedAt.toUtc().toIso8601String(),
      };
}

class DailyScannedNutritionSummary {
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final double fiberG;
  final double sugarG;
  final double waterMl;
  final int mealsCount;
  final int inPlanCount;
  final int swapCount;
  final int outOfPlanCount;

  const DailyScannedNutritionSummary({
    this.calories = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatsG = 0,
    this.fiberG = 0,
    this.sugarG = 0,
    this.waterMl = 0,
    this.mealsCount = 0,
    this.inPlanCount = 0,
    this.swapCount = 0,
    this.outOfPlanCount = 0,
  });
}

String formatLocalDateKey(DateTime dt) {
  final local = dt.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

double toDoubleOrZero(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

double round1(double v) => (v * 10).roundToDouble() / 10;

double nonNeg1(double v) => v < 0 ? 0.0 : round1(v);

String formatApproxWeightRangeAr(
  double grams, {
  double? minGrams,
  double? maxGrams,
  bool exactLabel = false,
}) {
  if (grams <= 0) {
    return safeTr('foodScanner.unspecifiedWeight', fallback: 'غير محدد');
  }
  if (exactLabel) {
    return safeTr(
      'foodScanner.exactGrams',
      args: [grams.round().toString()],
      fallback: '${grams.round()} جم',
    );
  }
  if (minGrams != null &&
      maxGrams != null &&
      minGrams > 0 &&
      maxGrams > minGrams) {
    return safeTr(
      'foodScanner.approxWeightRange',
      args: [minGrams.round().toString(), maxGrams.round().toString()],
      fallback: 'من ${minGrams.round()} إلى ${maxGrams.round()} جم',
    );
  }
  if (grams < 25) {
    final int low = (grams - 2).round().clamp(1, 24);
    final int high = (grams + 2).round().clamp(low + 1, 30);
    return safeTr(
      'foodScanner.approxWeightRange',
      args: [low.toString(), high.toString()],
      fallback: 'من $low إلى $high جم',
    );
  }
  int low = ((grams * 0.93) / 5).round() * 5;
  int high = ((grams * 1.07) / 5).round() * 5;
  if (low < 5) low = 5;
  if (high <= low) {
    low = (low - 5).clamp(5, 99999);
    high = low + 10;
  }
  return safeTr(
    'foodScanner.approxWeightRange',
    args: [low.toString(), high.toString()],
    fallback: 'من $low إلى $high جم',
  );
}
