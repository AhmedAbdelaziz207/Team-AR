import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

/// Pure deterministic single-source-of-truth math for [FoodScanResult].
class FoodScanMath {
  FoodScanMath._();

  static FoodScanResult recompute(FoodScanResult r) {
    if (r.items.isEmpty) return r;
    final adj = _sumApplied(r.quickAdjustments);

    final baseW = r.items.fold<double>(0, (s, i) => s + i.estimatedGrams);
    final baseWMin =
        r.items.fold<double>(0, (s, i) => s + i.effectiveWeightMinGrams);
    final baseWMax =
        r.items.fold<double>(0, (s, i) => s + i.effectiveWeightMaxGrams);
    final baseCal = r.items.fold<double>(0, (s, i) => s + i.calories);
    final baseCalMin = r.items.fold<double>(0, (s, i) => s + i.caloriesMin);
    final baseCalMax = r.items.fold<double>(0, (s, i) => s + i.caloriesMax);
    final baseP = r.items.fold<double>(0, (s, i) => s + i.proteinG);
    final baseC = r.items.fold<double>(0, (s, i) => s + i.carbsG);
    final baseF = r.items.fold<double>(0, (s, i) => s + i.fatsG);
    final baseSat = r.items.fold<double>(0, (s, i) => s + i.saturatedFatG);
    final baseFib = r.items.fold<double>(0, (s, i) => s + i.fiberG);
    final baseSug = r.items.fold<double>(0, (s, i) => s + i.sugarG);
    final baseSod = r.items.fold<double>(0, (s, i) => s + i.sodiumMg);

    double wSum = 0;
    double cSum = 0;
    for (final i in r.items) {
      final w = i.calories > 0
          ? i.calories
          : (i.estimatedGrams > 0 ? i.estimatedGrams : 1.0);
      wSum += w;
      cSum += i.confidencePct * w;
    }
    final nextConfidence =
        wSum > 0 ? (cSum / wSum).round().clamp(1, 100) : r.confidenceScore;

    return r.copyWith(
      estimatedWeightGrams: nonNeg1(baseW + adj.w),
      weightMinGrams: nonNeg1(baseWMin + adj.w),
      weightMaxGrams: nonNeg1(baseWMax + adj.w),
      totalCalories: nonNeg1(baseCal + adj.cal),
      caloriesMin: nonNeg1(baseCalMin + adj.cal),
      caloriesMax: nonNeg1(baseCalMax + adj.cal),
      proteinG: nonNeg1(baseP + adj.p),
      carbsG: nonNeg1(baseC + adj.c),
      fatsG: nonNeg1(baseF + adj.f),
      saturatedFatG: nonNeg1(baseSat + adj.sat),
      fiberG: nonNeg1(baseFib + adj.fib),
      sugarG: nonNeg1(baseSug + adj.sug),
      sodiumMg: nonNeg1(baseSod + adj.sod),
      confidenceScore: nextConfidence,
    );
  }

  static FoodScanResult scale(FoodScanResult r, double factor) {
    if (factor == 1.0) return r;
    final scaledItems = r.items.map((e) => e.scaled(factor)).toList();
    if (scaledItems.isNotEmpty) {
      return recompute(
        r.copyWith(
          items: scaledItems,
          waterMl: round1(r.waterMl * factor),
          isCalibratedByUser: true,
        ),
      );
    }
    return r.copyWith(
      estimatedWeightGrams: round1(r.estimatedWeightGrams * factor),
      weightMinGrams: round1(r.effectiveWeightMinGrams * factor),
      weightMaxGrams: round1(r.effectiveWeightMaxGrams * factor),
      waterMl: round1(r.waterMl * factor),
      totalCalories: round1(r.totalCalories * factor),
      caloriesMin: round1(r.effectiveCaloriesMin * factor),
      caloriesMax: round1(r.effectiveCaloriesMax * factor),
      proteinG: round1(r.proteinG * factor),
      carbsG: round1(r.carbsG * factor),
      fatsG: round1(r.fatsG * factor),
      saturatedFatG: round1(r.saturatedFatG * factor),
      fiberG: round1(r.fiberG * factor),
      sugarG: round1(r.sugarG * factor),
      sodiumMg: round1(r.sodiumMg * factor),
      isCalibratedByUser: true,
    );
  }

  static FoodScanResult applyCalibration(
    FoodScanResult r, {
    List<ScannedFoodItem>? items,
    List<QuickCalibrationAdjustment>? quickAdjustments,
    ContainerSizeHint? containerSizeHint,
  }) {
    final nextAdjustments = quickAdjustments ?? r.quickAdjustments;
    final nextItems = items ?? r.items;

    if (nextItems.isNotEmpty) {
      return recompute(
        r.copyWith(
          items: nextItems,
          quickAdjustments: nextAdjustments,
          containerSizeHint: containerSizeHint ?? r.containerSizeHint,
          isCalibratedByUser: true,
          isSynced: false,
        ),
      );
    }

    final prevSums = _sumApplied(r.quickAdjustments);
    final nextSums = _sumApplied(nextAdjustments);
    return r.copyWith(
      quickAdjustments: nextAdjustments,
      containerSizeHint: containerSizeHint ?? r.containerSizeHint,
      estimatedWeightGrams:
          nonNeg1(r.estimatedWeightGrams - prevSums.w + nextSums.w),
      weightMinGrams:
          nonNeg1(r.effectiveWeightMinGrams - prevSums.w + nextSums.w),
      weightMaxGrams:
          nonNeg1(r.effectiveWeightMaxGrams - prevSums.w + nextSums.w),
      totalCalories: nonNeg1(r.totalCalories - prevSums.cal + nextSums.cal),
      caloriesMin:
          nonNeg1(r.effectiveCaloriesMin - prevSums.cal + nextSums.cal),
      caloriesMax:
          nonNeg1(r.effectiveCaloriesMax - prevSums.cal + nextSums.cal),
      proteinG: nonNeg1(r.proteinG - prevSums.p + nextSums.p),
      carbsG: nonNeg1(r.carbsG - prevSums.c + nextSums.c),
      fatsG: nonNeg1(r.fatsG - prevSums.f + nextSums.f),
      saturatedFatG: nonNeg1(r.saturatedFatG - prevSums.sat + nextSums.sat),
      fiberG: nonNeg1(r.fiberG - prevSums.fib + nextSums.fib),
      sugarG: nonNeg1(r.sugarG - prevSums.sug + nextSums.sug),
      sodiumMg: nonNeg1(r.sodiumMg - prevSums.sod + nextSums.sod),
      isCalibratedByUser: true,
      isSynced: false,
    );
  }

  static ({
    double w,
    double cal,
    double p,
    double c,
    double f,
    double sat,
    double fib,
    double sug,
    double sod,
  }) _sumApplied(List<QuickCalibrationAdjustment> adjustments) {
    double w = 0, cal = 0, p = 0, c = 0, f = 0, sat = 0, fib = 0, sug = 0, sod = 0;
    for (final adj in adjustments) {
      if (adj.applied) {
        w += adj.deltaWeightG;
        cal += adj.deltaCalories;
        p += adj.deltaProteinG;
        c += adj.deltaCarbsG;
        f += adj.deltaFatsG;
        sat += adj.deltaSaturatedFatG;
        fib += adj.deltaFiberG;
        sug += adj.deltaSugarG;
        sod += adj.deltaSodiumMg;
      }
    }
    return (
      w: w,
      cal: cal,
      p: p,
      c: c,
      f: f,
      sat: sat,
      fib: fib,
      sug: sug,
      sod: sod,
    );
  }
}
