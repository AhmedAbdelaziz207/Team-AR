import 'package:team_ar/features/food_scanner/models/food_scan_components.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_json_mapper.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_math.dart';
import 'package:team_ar/features/food_scanner/models/nutrition_format.dart';

export 'package:team_ar/features/food_scanner/models/food_scan_components.dart';
export 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';
export 'package:team_ar/features/food_scanner/models/nutrition_format.dart';

/// Complete nutrition + hydration analysis, health verdict, calibration, and plan-sync state.
/// Single source of truth: whenever [items] is non-empty, ALL totals (incl. fiber,
/// saturated fat, sugar, sodium, weight range, and calorie range) equal the exact sum
/// of [items] plus applied [quickAdjustments].
class FoodScanResult {
  final String id;
  final bool isFood;
  final ScanMode scanMode;
  final ScanSourceType sourceType;
  final ContainerSizeHint containerSizeHint;
  final String mealNameAr;
  final String mealNameEn;
  final String cookingMethodAr;
  final double estimatedWeightGrams;
  final double? weightMinGrams;
  final double? weightMaxGrams;
  final double waterMl;
  final double hydrationFactor;
  final DrinkType? drinkType;
  final String containerLabelAr;
  final int fillLevelPct;
  final double totalCalories;
  final double? caloriesMin;
  final double? caloriesMax;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final double saturatedFatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;
  final int healthScore;
  final int confidenceScore;
  final GlycemicLoadLevel glycemicLoad;
  final ProcessingLevel processingLevel;
  final HealthVerdict healthVerdict;
  final String verdictTitleAr;
  final String verdictSummaryAr;
  final List<String> prosAr;
  final List<String> consAr;
  final String howToImproveAr;
  final List<String> allergyWarnings;
  final String planAlignmentNoteAr;
  final String swapSuggestionAr;
  final String coachTipAr;
  final List<QuickCalibrationAdjustment> quickAdjustments;
  final List<ScannedFoodItem> items;
  final PlanMatchStatus planMatchStatus;
  final String? matchedMealLabel;
  final String? adoptedAsMealId;
  final String? adoptedAsMealLabel;
  final String? imageHash;
  final String? barcode;
  final String? modelUsed;
  final String? providerUsed;
  final bool learnedCalibrationApplied;
  final bool userConfirmedAccurate;
  final bool isCoachVerifiedPrior;
  final bool isCalibratedByUser;
  final bool isCacheHit;
  final bool isSynced;
  final DateTime scannedAt;
  final String? imagePath;

  const FoodScanResult({
    required this.id,
    required this.isFood,
    this.scanMode = ScanMode.plate,
    this.sourceType = ScanSourceType.aiPlate,
    this.containerSizeHint = ContainerSizeHint.mediumPlate,
    required this.mealNameAr,
    required this.mealNameEn,
    this.cookingMethodAr = '',
    required this.estimatedWeightGrams,
    this.weightMinGrams,
    this.weightMaxGrams,
    this.waterMl = 0,
    this.hydrationFactor = 1.0,
    this.drinkType,
    this.containerLabelAr = '',
    this.fillLevelPct = 0,
    required this.totalCalories,
    this.caloriesMin,
    this.caloriesMax,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    this.saturatedFatG = 0,
    required this.fiberG,
    required this.sugarG,
    this.sodiumMg = 0,
    required this.healthScore,
    this.confidenceScore = 85,
    this.glycemicLoad = GlycemicLoadLevel.medium,
    this.processingLevel = ProcessingLevel.minimallyProcessed,
    this.healthVerdict = HealthVerdict.moderate,
    this.verdictTitleAr = '',
    this.verdictSummaryAr = '',
    this.prosAr = const [],
    this.consAr = const [],
    this.howToImproveAr = '',
    this.allergyWarnings = const [],
    this.planAlignmentNoteAr = '',
    this.swapSuggestionAr = '',
    required this.coachTipAr,
    this.quickAdjustments = const [],
    required this.items,
    this.planMatchStatus = PlanMatchStatus.noPlan,
    this.matchedMealLabel,
    this.adoptedAsMealId,
    this.adoptedAsMealLabel,
    this.imageHash,
    this.barcode,
    this.modelUsed,
    this.providerUsed,
    this.learnedCalibrationApplied = false,
    this.userConfirmedAccurate = false,
    this.isCoachVerifiedPrior = false,
    this.isCalibratedByUser = false,
    this.isCacheHit = false,
    this.isSynced = false,
    required this.scannedAt,
    this.imagePath,
  });

  double get effectiveHydrationMl =>
      waterMl <= 0 ? 0 : (waterMl * hydrationFactor).roundToDouble();

  bool get isWaterOrDrink =>
      scanMode == ScanMode.water || (waterMl > 0 && drinkType != null);

  bool get isPureWater =>
      drinkType == DrinkType.pureWater && totalCalories <= 2;

  bool get isExactMeasurement =>
      sourceType == ScanSourceType.barcode ||
      sourceType == ScanSourceType.verifiedDb ||
      sourceType == ScanSourceType.waterQuick ||
      (items.isNotEmpty && items.every((i) => i.isUserAdjusted));

  double get effectiveWeightMinGrams {
    if (isExactMeasurement) return round1(estimatedWeightGrams);
    if (weightMinGrams != null &&
        weightMinGrams! > 0 &&
        weightMinGrams! <= estimatedWeightGrams) {
      return round1(weightMinGrams!);
    }
    return nonNeg1(estimatedWeightGrams * 0.90);
  }

  double get effectiveWeightMaxGrams {
    if (isExactMeasurement) return round1(estimatedWeightGrams);
    if (weightMaxGrams != null &&
        weightMaxGrams! >= estimatedWeightGrams &&
        weightMaxGrams! > 0) {
      return round1(weightMaxGrams!);
    }
    return nonNeg1(estimatedWeightGrams * 1.15);
  }

  double get effectiveCaloriesMin {
    if (isExactMeasurement) return round1(totalCalories);
    if (caloriesMin != null && caloriesMin! >= 0 && caloriesMin! <= totalCalories) {
      return round1(caloriesMin!);
    }
    if (estimatedWeightGrams <= 0) return round1(totalCalories);
    return nonNeg1(totalCalories * (effectiveWeightMinGrams / estimatedWeightGrams));
  }

  double get effectiveCaloriesMax {
    if (isExactMeasurement) return round1(totalCalories);
    if (caloriesMax != null && caloriesMax! >= totalCalories) {
      return round1(caloriesMax!);
    }
    if (estimatedWeightGrams <= 0) return round1(totalCalories);
    return nonNeg1(totalCalories * (effectiveWeightMaxGrams / estimatedGramsOr1));
  }

  double get estimatedGramsOr1 =>
      estimatedWeightGrams > 0 ? estimatedWeightGrams : 1;

  bool get hasCalorieRange =>
      !isExactMeasurement && (effectiveCaloriesMax - effectiveCaloriesMin) > 5;

  /// Percentage of meal calories derived from protein.
  double get proteinDensityPct => totalCalories <= 0
      ? 0
      : ((proteinG * 4) / totalCalories * 100).clamp(0, 100);

  String get approxWeightRangeAr => NutritionFormat.weightRange(
        estimatedWeightGrams,
        min: effectiveWeightMinGrams,
        max: effectiveWeightMaxGrams,
        exact: isExactMeasurement || scanMode != ScanMode.plate,
      );

  String get calorieRangeLabelAr => NutritionFormat.kcalRange(
        totalCalories,
        min: effectiveCaloriesMin,
        max: effectiveCaloriesMax,
      );

  /// Identifies the least-certain ingredient so users know exactly what to verify.
  ScannedFoodItem? get lowestConfidenceItem {
    if (items.isEmpty) return null;
    ScannedFoodItem lowest = items.first;
    for (final item in items.skip(1)) {
      if (item.confidencePct < lowest.confidencePct) {
        lowest = item;
      }
    }
    return lowest;
  }

  IngredientConfidenceTier get overallConfidenceTier {
    if (isExactMeasurement) return IngredientConfidenceTier.high;
    return IngredientConfidenceTier.fromPct(confidenceScore);
  }

  /// Replaces vague "88%" with transparent tier + reason.
  String get confidenceSummaryAr {
    if (sourceType == ScanSourceType.barcode) return 'باركود موثّق من المصنّع';
    if (sourceType == ScanSourceType.verifiedDb) return 'قاعدة غذائية موثّقة';
    if (sourceType == ScanSourceType.waterQuick) return 'حجم محدّد يدوياً';
    if (items.isNotEmpty && items.every((i) => i.isUserAdjusted)) {
      return 'أوزان مضبوطة يدوياً';
    }
    final tierLabel = NutritionFormat.confidenceTierLabel(overallConfidenceTier);
    final lowest = lowestConfidenceItem;
    if (lowest != null && lowest.confidencePct < 88 && !lowest.isUserAdjusted) {
      return '$tierLabel • راجع: ${lowest.nameAr}';
    }
    return tierLabel;
  }

  FoodScanResult copyWith({
    String? id,
    ScanMode? scanMode,
    ScanSourceType? sourceType,
    ContainerSizeHint? containerSizeHint,
    String? mealNameAr,
    String? mealNameEn,
    String? cookingMethodAr,
    double? estimatedWeightGrams,
    double? weightMinGrams,
    double? weightMaxGrams,
    double? waterMl,
    double? hydrationFactor,
    DrinkType? drinkType,
    String? containerLabelAr,
    int? fillLevelPct,
    double? totalCalories,
    double? caloriesMin,
    double? caloriesMax,
    double? proteinG,
    double? carbsG,
    double? fatsG,
    double? saturatedFatG,
    double? fiberG,
    double? sugarG,
    double? sodiumMg,
    int? healthScore,
    int? confidenceScore,
    GlycemicLoadLevel? glycemicLoad,
    ProcessingLevel? processingLevel,
    HealthVerdict? healthVerdict,
    String? verdictTitleAr,
    String? verdictSummaryAr,
    List<String>? prosAr,
    List<String>? consAr,
    String? howToImproveAr,
    List<String>? allergyWarnings,
    String? planAlignmentNoteAr,
    String? swapSuggestionAr,
    String? coachTipAr,
    List<QuickCalibrationAdjustment>? quickAdjustments,
    List<ScannedFoodItem>? items,
    PlanMatchStatus? planMatchStatus,
    String? matchedMealLabel,
    String? adoptedAsMealId,
    String? adoptedAsMealLabel,
    String? imageHash,
    String? barcode,
    String? modelUsed,
    String? providerUsed,
    bool? learnedCalibrationApplied,
    bool? userConfirmedAccurate,
    bool? isCoachVerifiedPrior,
    bool? isCalibratedByUser,
    bool? isCacheHit,
    bool? isSynced,
    DateTime? scannedAt,
    String? imagePath,
  }) =>
      FoodScanResult(
        id: id ?? this.id,
        isFood: isFood,
        scanMode: scanMode ?? this.scanMode,
        sourceType: sourceType ?? this.sourceType,
        containerSizeHint: containerSizeHint ?? this.containerSizeHint,
        mealNameAr: mealNameAr ?? this.mealNameAr,
        mealNameEn: mealNameEn ?? this.mealNameEn,
        cookingMethodAr: cookingMethodAr ?? this.cookingMethodAr,
        estimatedWeightGrams: estimatedWeightGrams ?? this.estimatedWeightGrams,
        weightMinGrams: weightMinGrams ?? this.weightMinGrams,
        weightMaxGrams: weightMaxGrams ?? this.weightMaxGrams,
        waterMl: waterMl ?? this.waterMl,
        hydrationFactor: hydrationFactor ?? this.hydrationFactor,
        drinkType: drinkType ?? this.drinkType,
        containerLabelAr: containerLabelAr ?? this.containerLabelAr,
        fillLevelPct: fillLevelPct ?? this.fillLevelPct,
        totalCalories: totalCalories ?? this.totalCalories,
        caloriesMin: caloriesMin ?? this.caloriesMin,
        caloriesMax: caloriesMax ?? this.caloriesMax,
        proteinG: proteinG ?? this.proteinG,
        carbsG: carbsG ?? this.carbsG,
        fatsG: fatsG ?? this.fatsG,
        saturatedFatG: saturatedFatG ?? this.saturatedFatG,
        fiberG: fiberG ?? this.fiberG,
        sugarG: sugarG ?? this.sugarG,
        sodiumMg: sodiumMg ?? this.sodiumMg,
        healthScore: healthScore ?? this.healthScore,
        confidenceScore: confidenceScore ?? this.confidenceScore,
        glycemicLoad: glycemicLoad ?? this.glycemicLoad,
        processingLevel: processingLevel ?? this.processingLevel,
        healthVerdict: healthVerdict ?? this.healthVerdict,
        verdictTitleAr: verdictTitleAr ?? this.verdictTitleAr,
        verdictSummaryAr: verdictSummaryAr ?? this.verdictSummaryAr,
        prosAr: prosAr ?? this.prosAr,
        consAr: consAr ?? this.consAr,
        howToImproveAr: howToImproveAr ?? this.howToImproveAr,
        allergyWarnings: allergyWarnings ?? this.allergyWarnings,
        planAlignmentNoteAr: planAlignmentNoteAr ?? this.planAlignmentNoteAr,
        swapSuggestionAr: swapSuggestionAr ?? this.swapSuggestionAr,
        coachTipAr: coachTipAr ?? this.coachTipAr,
        quickAdjustments: quickAdjustments ?? this.quickAdjustments,
        items: items ?? this.items,
        planMatchStatus: planMatchStatus ?? this.planMatchStatus,
        matchedMealLabel: matchedMealLabel ?? this.matchedMealLabel,
        adoptedAsMealId: adoptedAsMealId ?? this.adoptedAsMealId,
        adoptedAsMealLabel: adoptedAsMealLabel ?? this.adoptedAsMealLabel,
        imageHash: imageHash ?? this.imageHash,
        barcode: barcode ?? this.barcode,
        modelUsed: modelUsed ?? this.modelUsed,
        providerUsed: providerUsed ?? this.providerUsed,
        learnedCalibrationApplied:
            learnedCalibrationApplied ?? this.learnedCalibrationApplied,
        userConfirmedAccurate:
            userConfirmedAccurate ?? this.userConfirmedAccurate,
        isCoachVerifiedPrior: isCoachVerifiedPrior ?? this.isCoachVerifiedPrior,
        isCalibratedByUser: isCalibratedByUser ?? this.isCalibratedByUser,
        isCacheHit: isCacheHit ?? this.isCacheHit,
        isSynced: isSynced ?? this.isSynced,
        scannedAt: scannedAt ?? this.scannedAt,
        imagePath: imagePath ?? this.imagePath,
      );

  FoodScanResult withRecomputedTotals() => FoodScanMath.recompute(this);

  FoodScanResult scaled(double factor) => FoodScanMath.scale(this, factor);

  FoodScanResult applyCalibration({
    List<ScannedFoodItem>? items,
    List<QuickCalibrationAdjustment>? quickAdjustments,
    ContainerSizeHint? containerSizeHint,
  }) =>
      FoodScanMath.applyCalibration(
        this,
        items: items,
        quickAdjustments: quickAdjustments,
        containerSizeHint: containerSizeHint,
      );

  factory FoodScanResult.fromJson(Map<String, dynamic> json) =>
      FoodScanJsonMapper.fromJson(json);

  factory FoodScanResult.fromSupabaseRow(Map<String, dynamic> row) =>
      FoodScanJsonMapper.fromSupabaseRow(row);

  Map<String, dynamic> toJson() => FoodScanJsonMapper.toJson(this);

  Map<String, dynamic> toSupabaseUpsert(String traineeId) =>
      FoodScanJsonMapper.toSupabaseUpsert(this, traineeId);
}
