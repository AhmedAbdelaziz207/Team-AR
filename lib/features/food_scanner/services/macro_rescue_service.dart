import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/food_ai_learning_service.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';

/// A suggested zero-AI Egyptian meal combo closing remaining daily macros.
class MacroRescueOption {
  final String titleAr;
  final String subtitleAr;
  final VerifiedFoodEntry primaryEntry;
  final double primaryGrams;
  final VerifiedFoodEntry? sideEntry;
  final double sideGrams;
  final double totalCalories;
  final double totalProteinG;

  const MacroRescueOption({
    required this.titleAr,
    required this.subtitleAr,
    required this.primaryEntry,
    required this.primaryGrams,
    this.sideEntry,
    this.sideGrams = 0,
    required this.totalCalories,
    required this.totalProteinG,
  });
}

/// Top recurring personal meal extracted in O(N) for 1-tap Zero-Cost cloning.
class HabitualMealTemplate {
  final FoodScanResult template;
  final int occurrences;

  const HabitualMealTemplate({
    required this.template,
    required this.occurrences,
  });
}

/// Deterministic Pre-Meal Macro Rescue & Habitual Plate Cloning engine.
/// Zero network calls, zero AI quota consumption, 100% grounded in verified DB.
class MacroRescueService {
  MacroRescueService._();

  /// Extracts up to [maxItems] most frequently logged non-water meals in O(N).
  static List<HabitualMealTemplate> extractTopHabitualMeals(
    List<FoodScanResult> history, {
    int maxItems = 3,
  }) {
    if (history.isEmpty) return const [];
    final counts = <String, int>{};
    final latestByKey = <String, FoodScanResult>{};

    for (final scan in history) {
      if (scan.scanMode == ScanMode.water || scan.totalCalories < 25) continue;
      final key = FoodAiLearningService.normalizeFoodKey(scan.mealNameAr);
      if (key.isEmpty) continue;
      counts[key] = (counts[key] ?? 0) + 1;
      latestByKey.putIfAbsent(key, () => scan);
    }

    final sortedKeys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

    return sortedKeys
        .take(maxItems)
        .map(
          (k) => HabitualMealTemplate(
            template: latestByKey[k]!,
            occurrences: counts[k]!,
          ),
        )
        .toList();
  }

  /// Deterministically builds 3 Egyptian meal options matching remaining kcal & protein.
  static List<MacroRescueOption> buildRescueOptions({
    required DailyScannedNutritionSummary todayTotals,
    required TraineeDietContext? dietContext,
  }) {
    final targetCal = (dietContext != null && dietContext.targetCalories > 0)
        ? dietContext.targetCalories
        : 2100.0;
    final targetProt = (dietContext != null && dietContext.targetProteinG > 0)
        ? dietContext.targetProteinG
        : 150.0;

    final consumedCal = (dietContext != null && dietContext.consumedCaloriesToday > 0)
        ? dietContext.consumedCaloriesToday
        : todayTotals.calories;
    final consumedProt = (dietContext != null && dietContext.consumedProteinToday > 0)
        ? dietContext.consumedProteinToday
        : todayTotals.proteinG;

    final remCal = (targetCal - consumedCal).clamp(140.0, 1100.0);
    final remProt = (targetProt - consumedProt).clamp(18.0, 85.0);

    VerifiedFoodEntry byId(String id) =>
        VerifiedArabicFoodDb.entries.firstWhere(
          (e) => e.id == id,
          orElse: () => VerifiedArabicFoodDb.entries.first,
        );

    final chicken = byId('chicken_grilled');
    final rice = byId('rice_cooked');
    final quraish = byId('quraish');
    final baladi = byId('baladi_bread');
    final tuna = byId('tuna_water');
    final potato = byId('potato_boiled');

    // Option 1: Grilled Chicken + Rice (if budget allows)
    final chGrams = ((remProt / chicken.proteinPer100) * 100).clamp(110.0, 230.0);
    final chCal = (chGrams / 100) * chicken.kcalPer100;
    final riceGrams = remCal - chCal > 110
        ? (((remCal - chCal) / rice.kcalPer100) * 100).clamp(80.0, 200.0)
        : 0.0;
    final opt1Cal = chCal + (riceGrams / 100) * rice.kcalPer100;
    final opt1Prot = (chGrams / 100) * chicken.proteinPer100 +
        (riceGrams / 100) * rice.proteinPer100;

    // Option 2: Quraish Cheese + Half Baladi Loaf
    final qGrams = ((remProt * 0.75 / quraish.proteinPer100) * 100).clamp(130.0, 260.0);
    final qCal = (qGrams / 100) * quraish.kcalPer100;
    final breadGrams = remCal - qCal > 110 ? 48.0 : 0.0;
    final opt2Cal = qCal + (breadGrams / 100) * baladi.kcalPer100;
    final opt2Prot = (qGrams / 100) * quraish.proteinPer100 +
        (breadGrams / 100) * baladi.proteinPer100;

    // Option 3: Drained Tuna + Boiled Potato
    const tunaGrams = 130.0;
    final tunaCal = (tunaGrams / 100) * tuna.kcalPer100;
    final potGrams = remCal - tunaCal > 95
        ? (((remCal - tunaCal) / potato.kcalPer100) * 100).clamp(100.0, 220.0)
        : 0.0;
    final opt3Cal = tunaCal + (potGrams / 100) * potato.kcalPer100;
    final opt3Prot = (tunaGrams / 100) * tuna.proteinPer100 +
        (potGrams / 100) * potato.proteinPer100;

    return [
      MacroRescueOption(
        titleAr: 'وجبة إقفال البروتين المشبعة',
        subtitleAr: riceGrams > 0
            ? '${chGrams.round()} جم صدور مشوية + ${riceGrams.round()} جم أرز مطبوخ'
            : '${chGrams.round()} جم صدور دجاج مشوية صافي + سلطة',
        primaryEntry: chicken,
        primaryGrams: chGrams,
        sideEntry: riceGrams > 0 ? rice : null,
        sideGrams: riceGrams,
        totalCalories: round1(opt1Cal),
        totalProteinG: round1(opt1Prot),
      ),
      MacroRescueOption(
        titleAr: 'عشاء مصري سريع وخفيف',
        subtitleAr: breadGrams > 0
            ? '${qGrams.round()} جم جبنة قريش + نصف رغيف بلدي'
            : '${qGrams.round()} جم جبنة قريش بالطماطم والخيار',
        primaryEntry: quraish,
        primaryGrams: qGrams,
        sideEntry: breadGrams > 0 ? baladi : null,
        sideGrams: breadGrams,
        totalCalories: round1(opt2Cal),
        totalProteinG: round1(opt2Prot),
      ),
      MacroRescueOption(
        titleAr: 'إنقاذ سريع عالي البروتين',
        subtitleAr: potGrams > 0
            ? 'علبة تونة مصفاة (130 جم) + ${potGrams.round()} جم بطاطس مسلوقة'
            : 'علبة تونة مصفاة بالليمون (130 جم)',
        primaryEntry: tuna,
        primaryGrams: tunaGrams,
        sideEntry: potGrams > 0 ? potato : null,
        sideGrams: potGrams,
        totalCalories: round1(opt3Cal),
        totalProteinG: round1(opt3Prot),
      ),
    ];
  }
}
