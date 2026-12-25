import 'package:team_ar/features/food_scanner/models/food_scan_components.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_json_mapper.dart';

export 'package:team_ar/features/food_scanner/models/food_scan_components.dart';
export 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

/// Complete nutrition + hydration analysis, health verdict, calibration, and plan-sync state.
class FoodScanResult {
  final String id;
  final bool isFood;
  final ScanMode scanMode;
  final ScanSourceType sourceType;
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

  /// Percentage of meal calories derived from protein (crucial for cutting/athletes).
  double get proteinDensityPct => totalCalories <= 0
      ? 0
      : ((proteinG * 4) / totalCalories * 100).clamp(0, 100);

  String get approxWeightRangeAr => formatApproxWeightRangeAr(
        estimatedWeightGrams,
        minGrams: weightMinGrams,
        maxGrams: weightMaxGrams,
        exactLabel: scanMode != ScanMode.plate || sourceType.isZeroAi,
      );

  FoodScanResult copyWith({
    String? id,
    ScanMode? scanMode,
    ScanSourceType? sourceType,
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

  /// Returns a portion-scaled copy without mutating the base scan.
  FoodScanResult scaled(double factor) {
    if (factor == 1.0) return this;
    return copyWith(
      estimatedWeightGrams: round1(estimatedWeightGrams * factor),
      weightMinGrams:
          weightMinGrams != null ? round1(weightMinGrams! * factor) : null,
      weightMaxGrams:
          weightMaxGrams != null ? round1(weightMaxGrams! * factor) : null,
      waterMl: round1(waterMl * factor),
      totalCalories: round1(totalCalories * factor),
      proteinG: round1(proteinG * factor),
      carbsG: round1(carbsG * factor),
      fatsG: round1(fatsG * factor),
      saturatedFatG: round1(saturatedFatG * factor),
      fiberG: round1(fiberG * factor),
      sugarG: round1(sugarG * factor),
      sodiumMg: round1(sodiumMg * factor),
      items: items.map((e) => e.scaled(factor)).toList(),
      isCalibratedByUser: true,
    );
  }

  /// Deterministically applies edited [items] and/or toggled [quickAdjustments].
  FoodScanResult applyCalibration({
    List<ScannedFoodItem>? items,
    List<QuickCalibrationAdjustment>? quickAdjustments,
  }) {
    final nextAdjustments = quickAdjustments ?? this.quickAdjustments;
    final nextSums = _sumApplied(nextAdjustments);

    if (items != null) {
      final baseW = items.fold<double>(0, (s, i) => s + i.estimatedGrams);
      final baseCal = items.fold<double>(0, (s, i) => s + i.calories);
      final baseP = items.fold<double>(0, (s, i) => s + i.proteinG);
      final baseC = items.fold<double>(0, (s, i) => s + i.carbsG);
      final baseF = items.fold<double>(0, (s, i) => s + i.fatsG);

      final prevW = this.items.fold<double>(0, (s, i) => s + i.estimatedGrams);
      final ratio = prevW > 0 ? (baseW / prevW) : 1.0;

      return copyWith(
        items: items,
        quickAdjustments: nextAdjustments,
        estimatedWeightGrams: nonNeg1(baseW + nextSums.$1),
        weightMinGrams: 0,
        weightMaxGrams: 0,
        totalCalories: nonNeg1(baseCal + nextSums.$2),
        proteinG: nonNeg1(baseP + nextSums.$3),
        carbsG: nonNeg1(baseC + nextSums.$4),
        fatsG: nonNeg1(baseF + nextSums.$5),
        fiberG: nonNeg1(fiberG * ratio),
        sugarG: nonNeg1(sugarG * ratio),
        saturatedFatG: nonNeg1(saturatedFatG * ratio),
        sodiumMg: nonNeg1(sodiumMg * ratio),
        isCalibratedByUser: true,
        isSynced: false,
      );
    }

    final prevSums = _sumApplied(this.quickAdjustments);
    return copyWith(
      quickAdjustments: nextAdjustments,
      estimatedWeightGrams:
          nonNeg1(estimatedWeightGrams - prevSums.$1 + nextSums.$1),
      weightMinGrams: 0,
      weightMaxGrams: 0,
      totalCalories: nonNeg1(totalCalories - prevSums.$2 + nextSums.$2),
      proteinG: nonNeg1(proteinG - prevSums.$3 + nextSums.$3),
      carbsG: nonNeg1(carbsG - prevSums.$4 + nextSums.$4),
      fatsG: nonNeg1(fatsG - prevSums.$5 + nextSums.$5),
      isCalibratedByUser: true,
      isSynced: false,
    );
  }

  static (double, double, double, double, double) _sumApplied(
    List<QuickCalibrationAdjustment> adjustments,
  ) {
    double w = 0, cal = 0, p = 0, c = 0, f = 0;
    for (final adj in adjustments) {
      if (adj.applied) {
        w += adj.deltaWeightG;
        cal += adj.deltaCalories;
        p += adj.deltaProteinG;
        c += adj.deltaCarbsG;
        f += adj.deltaFatsG;
      }
    }
    return (w, cal, p, c, f);
  }

  factory FoodScanResult.fromJson(Map<String, dynamic> json) =>
      FoodScanJsonMapper.fromJson(json);

  factory FoodScanResult.fromSupabaseRow(Map<String, dynamic> row) =>
      FoodScanJsonMapper.fromSupabaseRow(row);

  Map<String, dynamic> toJson() => FoodScanJsonMapper.toJson(this);

  Map<String, dynamic> toSupabaseUpsert(String traineeId) =>
      FoodScanJsonMapper.toSupabaseUpsert(this, traineeId);
}
