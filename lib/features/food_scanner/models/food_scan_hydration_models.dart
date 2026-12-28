import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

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

/// Single water or beverage hydration record synced across Scanner & Diary.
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
