import 'dart:io';

import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/diet_plan_matcher_service.dart';
import 'package:team_ar/features/food_scanner/services/food_ai_learning_service.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';

/// Pure deterministic reconciler keeping live consumed calories, macros,
/// and daily hydration totals synchronized after every scan, edit, or undo.
class FoodScanContextReconciler {
  FoodScanContextReconciler._();

  static ({FoodScanResult stamped, PlanMatchEvaluation evaluation})
      stampWithEvaluation({
    required FoodScanResult scan,
    required TraineeDietContext context,
  }) {
    final eval = DietPlanMatcherService.evaluate(scan: scan, context: context);
    final stamped = scan.copyWith(
      planMatchStatus: eval.status,
      matchedMealLabel: eval.bestMealSlot?.labelAr,
      allergyWarnings: eval.detectedAllergens,
      healthVerdict: eval.detectedAllergens.isNotEmpty
          ? HealthVerdict.avoid
          : scan.healthVerdict,
    );
    return (stamped: stamped, evaluation: eval);
  }

  static TraineeDietContext? recomputeLiveContext({
    required TraineeDietContext? base,
    required List<FoodScanResult> history,
    required List<HydrationLogEntry> hydrationLogs,
  }) {
    if (base == null) return null;

    double cCal = 0, cP = 0, cC = 0, cF = 0;
    for (final slot in base.meals) {
      if (slot.isConsumed) {
        cCal += slot.calories;
        cP += slot.proteinG;
        cC += slot.carbsG;
        cF += slot.fatsG;
      }
    }

    final now = DateTime.now();
    for (final scan in history) {
      final d = scan.scannedAt.toLocal();
      final isToday =
          d.year == now.year && d.month == now.month && d.day == now.day;
      if (isToday && scan.adoptedAsMealId == null) {
        cCal += scan.totalCalories;
        cP += scan.proteinG;
        cC += scan.carbsG;
        cF += scan.fatsG;
      }
    }

    final waterMl = HydrationSyncService.sumEffectiveMl(hydrationLogs);
    final personalPriors =
        FoodAiLearningService.extractPersonalPortionPriors(history);
    return base.copyWith(
      consumedCaloriesToday: cCal,
      consumedProteinToday: cP,
      consumedCarbsToday: cC,
      consumedFatsToday: cF,
      consumedWaterMlToday: waterMl,
      personalPortionPriors: personalPriors,
    );
  }

  static PlanMatchEvaluation? evaluateIfAvailable(
    FoodScanResult scan,
    TraineeDietContext? dietContext,
  ) =>
      dietContext == null
          ? null
          : DietPlanMatcherService.evaluate(scan: scan, context: dietContext);

  static File? resolveExistingImage(String? path) =>
      (path != null && path.isNotEmpty && File(path).existsSync())
          ? File(path)
          : null;

  static FoodScanResult toggleQuickAdjustmentOnBase(
    FoodScanResult base,
    String adjustmentId,
  ) {
    final nextAdj = base.quickAdjustments
        .map((a) => a.id == adjustmentId ? a.copyWith(applied: !a.applied) : a)
        .toList();
    return base.applyCalibration(quickAdjustments: nextAdj);
  }

  static FoodScanResult? updateItemGramsOnVisible(
    FoodScanResult visible,
    int index,
    double grams, {
    bool markUserAdjusted = true,
  }) {
    if (index < 0 || index >= visible.items.length) return null;
    final next = List<ScannedFoodItem>.from(visible.items);
    next[index] = next[index].scaledToGrams(
      grams,
      markUserAdjusted: markUserAdjusted,
    );
    return visible.applyCalibration(items: next);
  }

  static const List<String> _discreteUnitKeywords = [
    'عيش',
    'خبز',
    'رغيف',
    'توست',
    'بيض مسلوق',
    'موز',
    'تفاح',
    'واي بروتين',
    'سكوب',
    'تمر',
    'bread',
    'toast',
    'egg',
    'banana',
    'apple',
    'whey',
    'scoop',
  ];

  static bool _isDiscreteItem(ScannedFoodItem item) {
    final text = '${item.nameAr} ${item.nameEn}'.toLowerCase();
    return _discreteUnitKeywords.any(text.contains);
  }

  /// Rescales only unedited, non-discrete items when the trainee changes container size
  /// (e.g. "وعاء عميق" or "علبة دليفري") to correct low visual weight estimates without
  /// shrinking counted items like bread loaves, boiled eggs, or whey scoops.
  static FoodScanResult rescaleForContainer(
    FoodScanResult current,
    ContainerSizeHint nextHint,
  ) {
    final prevFactor = current.containerSizeHint.volumeMultiplier;
    final ratio = nextHint.volumeMultiplier / (prevFactor <= 0 ? 1.0 : prevFactor);
    if ((ratio - 1.0).abs() < 0.01) {
      return current.copyWith(containerSizeHint: nextHint);
    }
    final nextItems = current.items
        .map((item) =>
            (item.isUserAdjusted || _isDiscreteItem(item)) ? item : item.scaled(ratio))
        .toList();
    return current.applyCalibration(
      items: nextItems,
      containerSizeHint: nextHint,
    );
  }

  static FoodScanResult addVerifiedItemOnVisible(
    FoodScanResult visible,
    VerifiedFoodEntry entry,
    double grams,
  ) {
    final next = List<ScannedFoodItem>.from(visible.items)
      ..add(entry.toScannedItem(grams, isUserAdjusted: true));
    return visible.applyCalibration(items: next);
  }

  static FoodScanResult? removeItemOnVisible(FoodScanResult visible, int index) {
    if (index < 0 || index >= visible.items.length) return null;
    final next = List<ScannedFoodItem>.from(visible.items)..removeAt(index);
    return visible.applyCalibration(items: next);
  }
}
