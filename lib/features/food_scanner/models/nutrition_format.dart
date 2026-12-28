import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

/// Single unified formatting & display source of truth across Hero, Ingredients,
/// Details, History, Dialogs, and Diary. Prevents unit or rounding mismatches
/// (e.g. `12g` vs `11.5 جم` or `2g` vs `2.2 جم`).
class NutritionFormat {
  NutritionFormat._();

  static const String kcalUnitAr = 'سعرة';
  static const String gramUnitAr = 'جم';
  static const String mgUnitAr = 'ملجم';
  static const String mlUnitAr = 'مل';
  static const String literUnitAr = 'لتر';

  /// Formats a numeric value cleanly: integer when `.0`, exactly 1 decimal otherwise.
  static String number(double value) {
    final safe = value.isFinite ? (value < 0 ? 0.0 : value) : 0.0;
    final rounded = (safe * 10).roundToDouble() / 10;
    if (rounded == rounded.roundToDouble()) {
      return rounded.round().toString();
    }
    return rounded.toStringAsFixed(1);
  }

  /// Unified grams formatting used on Hero, Ingredients, Details, and Diary.
  /// Always rounds identically to 1 decimal place (trimmed only if exact `.0`).
  static String grams(double value) => '${number(value)} $gramUnitAr';

  /// Unified milligrams formatting (sodium).
  static String mg(double value) => '${value.round()} $mgUnitAr';

  /// Unified volume formatting (`600 مل` or `1.5 لتر`).
  static String volumeMl(double ml) {
    final safe = ml < 0 ? 0.0 : ml;
    if (safe >= 1000) {
      final liters = (safe / 100).roundToDouble() / 10;
      return '${liters == liters.roundToDouble() ? liters.round() : liters.toStringAsFixed(1)} $literUnitAr';
    }
    return '${safe.round()} $mlUnitAr';
  }

  /// Unified single calorie formatting (`670 سعرة`).
  static String kcal(double value) => '${value.round()} $kcalUnitAr';

  /// Unified calorie range formatting (`590–760 سعرة`, or exact `670 سعرة` when tight).
  static String kcalRange(
    double center, {
    double? min,
    double? max,
    bool includeUnit = true,
  }) {
    final lo = (min ?? center).round();
    final hi = (max ?? center).round();
    final unit = includeUnit ? ' $kcalUnitAr' : '';
    if (hi <= lo || (hi - lo) <= 5) {
      return '${center.round()}$unit';
    }
    return '$lo–$hi$unit';
  }

  /// Unified weight range formatting (`390–460 جم`, or exact `350 جم` when exact).
  static String weightRange(
    double center, {
    double? min,
    double? max,
    bool exact = false,
  }) {
    if (center <= 0) return 'غير محدد';
    if (exact) return '${center.round()} $gramUnitAr';
    final lo = (min ?? center).round();
    final hi = (max ?? center).round();
    if (hi <= lo || (hi - lo) <= 2) {
      return '${center.round()} $gramUnitAr';
    }
    return '$lo–$hi $gramUnitAr';
  }

  static String confidenceTierLabel(IngredientConfidenceTier tier) =>
      switch (tier) {
        IngredientConfidenceTier.high => 'ثقة عالية',
        IngredientConfidenceTier.medium => 'ثقة متوسطة',
        IngredientConfidenceTier.low => 'راجع الوزن',
      };
}
