import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

/// Represents a single planned meal slot inside the trainee's daily diet plan.
class PlanMealSlot {
  final String slotId;
  final int? legacyFoodType;
  final String? v2MealId;
  final String labelAr;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final bool isConsumed;
  final List<String> ingredientNames;

  const PlanMealSlot({
    required this.slotId,
    this.legacyFoodType,
    this.v2MealId,
    required this.labelAr,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    this.isConsumed = false,
    this.ingredientNames = const [],
  });

  Map<String, dynamic> toEdgeJson() => {
        'slot_id': slotId,
        'label_ar': labelAr,
        'calories': calories,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fats_g': fatsG,
        'is_consumed': isConsumed,
        'ingredients': ingredientNames,
      };
}

/// Active nutrition + hydration targets, allergies, and daily meal slots for a trainee.
class TraineeDietContext {
  final String traineeId;
  final String? role;
  final String? goal;
  final double? weightKg;
  final int? heightCm;
  final int? age;
  final String? gender;
  final String? allergies;
  final String? foodSystem;
  final double targetCalories;
  final double targetProteinG;
  final double targetCarbsG;
  final double targetFatsG;
  final double waterTargetLiters;
  final double consumedCaloriesToday;
  final double consumedProteinToday;
  final double consumedCarbsToday;
  final double consumedFatsToday;
  final double consumedWaterMlToday;
  final List<PlanMealSlot> meals;
  final List<Map<String, dynamic>> personalPortionPriors;

  const TraineeDietContext({
    required this.traineeId,
    this.role,
    this.goal,
    this.weightKg,
    this.heightCm,
    this.age,
    this.gender,
    this.allergies,
    this.foodSystem,
    this.targetCalories = 0,
    this.targetProteinG = 0,
    this.targetCarbsG = 0,
    this.targetFatsG = 0,
    this.waterTargetLiters = 3.0,
    this.consumedCaloriesToday = 0,
    this.consumedProteinToday = 0,
    this.consumedCarbsToday = 0,
    this.consumedFatsToday = 0,
    this.consumedWaterMlToday = 0,
    this.meals = const [],
    this.personalPortionPriors = const [],
  });

  bool get isCoachOrAdmin => const {
        'admin',
        'adimn',
        'administrator',
        'trainer',
      }.contains((role ?? '').trim().toLowerCase());

  bool get hasActivePlan => meals.isNotEmpty || targetCalories > 0;

  double get waterTargetMl => (waterTargetLiters * 1000).clamp(1500, 8000);

  double get remainingWaterMl =>
      (waterTargetMl - consumedWaterMlToday).clamp(0, 99999);

  double get waterProgress =>
      waterTargetMl > 0 ? (consumedWaterMlToday / waterTargetMl).clamp(0.0, 1.0) : 0.0;

  double get remainingCaloriesBeforeScan =>
      (targetCalories - consumedCaloriesToday).clamp(0, 99999);

  double get remainingProteinBeforeScan =>
      (targetProteinG - consumedProteinToday).clamp(0, 9999);

  double get remainingCarbsBeforeScan =>
      (targetCarbsG - consumedCarbsToday).clamp(0, 9999);

  double get remainingFatsBeforeScan =>
      (targetFatsG - consumedFatsToday).clamp(0, 9999);

  TraineeDietContext copyWith({
    double? consumedCaloriesToday,
    double? consumedProteinToday,
    double? consumedCarbsToday,
    double? consumedFatsToday,
    double? consumedWaterMlToday,
    double? waterTargetLiters,
    List<PlanMealSlot>? meals,
    List<Map<String, dynamic>>? personalPortionPriors,
  }) =>
      TraineeDietContext(
        traineeId: traineeId,
        role: role,
        goal: goal,
        weightKg: weightKg,
        heightCm: heightCm,
        age: age,
        gender: gender,
        allergies: allergies,
        foodSystem: foodSystem,
        targetCalories: targetCalories,
        targetProteinG: targetProteinG,
        targetCarbsG: targetCarbsG,
        targetFatsG: targetFatsG,
        waterTargetLiters: waterTargetLiters ?? this.waterTargetLiters,
        consumedCaloriesToday:
            consumedCaloriesToday ?? this.consumedCaloriesToday,
        consumedProteinToday: consumedProteinToday ?? this.consumedProteinToday,
        consumedCarbsToday: consumedCarbsToday ?? this.consumedCarbsToday,
        consumedFatsToday: consumedFatsToday ?? this.consumedFatsToday,
        consumedWaterMlToday: consumedWaterMlToday ?? this.consumedWaterMlToday,
        meals: meals ?? this.meals,
        personalPortionPriors:
            personalPortionPriors ?? this.personalPortionPriors,
      );

  Map<String, dynamic> toEdgeFunctionJson() => {
        'trainee_id': traineeId,
        'goal': goal,
        'weight_kg': weightKg,
        'height_cm': heightCm,
        'age': age,
        'gender': gender,
        'allergies': allergies,
        'food_system': foodSystem,
        'target_calories': targetCalories,
        'target_protein_g': targetProteinG,
        'target_carbs_g': targetCarbsG,
        'target_fats_g': targetFatsG,
        'water_target_liters': waterTargetLiters,
        'consumed_calories_today': consumedCaloriesToday,
        'consumed_water_ml_today': consumedWaterMlToday,
        'plan_meals': meals.map((m) => m.toEdgeJson()).toList(),
        if (personalPortionPriors.isNotEmpty)
          'personal_portion_priors': personalPortionPriors,
      };
}

/// Result of matching a scanned meal against the trainee's active diet plan.
class PlanMatchEvaluation {
  final PlanMatchStatus status;
  final int matchScorePct;
  final String headlineAr;
  final String explanationAr;
  final PlanMealSlot? bestMealSlot;
  final double calorieDelta;
  final double proteinDelta;
  final double carbsDelta;
  final double fatsDelta;
  final double remainingCaloriesAfterMeal;
  final double remainingProteinAfterMeal;
  final double remainingCarbsAfterMeal;
  final double remainingFatsAfterMeal;
  final String compensationAdviceAr;
  final List<String> detectedAllergens;

  const PlanMatchEvaluation({
    required this.status,
    required this.matchScorePct,
    required this.headlineAr,
    required this.explanationAr,
    this.bestMealSlot,
    this.calorieDelta = 0,
    this.proteinDelta = 0,
    this.carbsDelta = 0,
    this.fatsDelta = 0,
    this.remainingCaloriesAfterMeal = 0,
    this.remainingProteinAfterMeal = 0,
    this.remainingCarbsAfterMeal = 0,
    this.remainingFatsAfterMeal = 0,
    this.compensationAdviceAr = '',
    this.detectedAllergens = const [],
  });
}
