import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/diet_plan_matcher_service.dart';

FoodScanResult _makeScan({
  String id = 'scan_1',
  String mealNameAr = 'صدور دجاج مشوية مع أرز أبيض',
  String mealNameEn = 'Grilled Chicken Breast with White Rice',
  double weight = 350,
  double calories = 520,
  double protein = 44,
  double carbs = 56,
  double fats = 12,
  List<ScannedFoodItem>? items,
  List<QuickCalibrationAdjustment> quickAdjustments = const [],
  List<String> allergyWarnings = const [],
}) {
  return FoodScanResult(
    id: id,
    isFood: true,
    mealNameAr: mealNameAr,
    mealNameEn: mealNameEn,
    estimatedWeightGrams: weight,
    totalCalories: calories,
    proteinG: protein,
    carbsG: carbs,
    fatsG: fats,
    fiberG: 4,
    sugarG: 2,
    healthScore: 8,
    confidenceScore: 92,
    allergyWarnings: allergyWarnings,
    quickAdjustments: quickAdjustments,
    coachTipAr: 'وجبة متوازنة بعد التمرين.',
    items: items ??
        const [
          ScannedFoodItem(
            nameAr: 'صدر دجاج مشوي',
            nameEn: 'Grilled chicken breast',
            estimatedGrams: 180,
            calories: 300,
            proteinG: 40,
            carbsG: 0,
            fatsG: 7,
          ),
          ScannedFoodItem(
            nameAr: 'أرز أبيض مطبوخ',
            nameEn: 'Cooked white rice',
            estimatedGrams: 170,
            calories: 220,
            proteinG: 4,
            carbsG: 56,
            fatsG: 5,
          ),
        ],
    scannedAt: DateTime(2026, 12, 8, 14, 30),
  );
}

TraineeDietContext _makeContext({
  String? allergies,
  double targetCalories = 2100,
  double consumedCaloriesToday = 450,
  List<PlanMealSlot>? meals,
}) {
  return TraineeDietContext(
    traineeId: 'trainee_123',
    goal: 'تنشيف',
    weightKg: 82,
    allergies: allergies,
    targetCalories: targetCalories,
    targetProteinG: 165,
    targetCarbsG: 210,
    targetFatsG: 65,
    consumedCaloriesToday: consumedCaloriesToday,
    consumedProteinToday: 35,
    consumedCarbsToday: 45,
    consumedFatsToday: 12,
    meals: meals ??
        const [
          PlanMealSlot(
            slotId: 'v2_breakfast',
            v2MealId: 'm_1',
            labelAr: 'الفطار',
            calories: 450,
            proteinG: 35,
            carbsG: 45,
            fatsG: 12,
            isConsumed: true,
            ingredientNames: ['بيض مسلوق', 'شوفان', 'حليب'],
          ),
          PlanMealSlot(
            slotId: 'v2_lunch',
            v2MealId: 'm_2',
            labelAr: 'الغداء',
            calories: 540,
            proteinG: 45,
            carbsG: 58,
            fatsG: 13,
            isConsumed: false,
            ingredientNames: ['صدور دجاج', 'أرز أبيض', 'سلطة خضراء'],
          ),
        ],
  );
}

void main() {
  group('DietPlanMatcherService.evaluate', () {
    test('detects inPlan when ingredients and macros align closely', () {
      final scan = _makeScan();
      final context = _makeContext();

      final eval = DietPlanMatcherService.evaluate(
        scan: scan,
        context: context,
      );

      expect(eval.status, equals(PlanMatchStatus.inPlan));
      expect(eval.bestMealSlot?.slotId, equals('v2_lunch'));
      expect(eval.matchScorePct, greaterThanOrEqualTo(75));
      expect(eval.remainingCaloriesAfterMeal, closeTo(1130, 0.1));
    });

    test('proposes smartSwap for macro-equivalent non-identical dish', () {
      final scan = _makeScan(
        mealNameAr: 'سمك فيليه مشوي مع بطاطا حلوة',
        mealNameEn: 'Grilled Fish Fillet & Sweet Potato',
        calories: 525,
        protein: 41,
        carbs: 55,
        fats: 13,
        items: const [
          ScannedFoodItem(
            nameAr: 'فيليه قشر بياض مشوي',
            nameEn: 'Grilled white fish fillet',
            estimatedGrams: 200,
            calories: 315,
            proteinG: 38,
            carbsG: 0,
            fatsG: 10,
          ),
          ScannedFoodItem(
            nameAr: 'بطاطا حلوة مشوية',
            nameEn: 'Roasted sweet potato',
            estimatedGrams: 220,
            calories: 210,
            proteinG: 3,
            carbsG: 55,
            fatsG: 3,
          ),
        ],
      );

      final eval = DietPlanMatcherService.evaluate(
        scan: scan,
        context: _makeContext(),
      );

      expect(eval.status, equals(PlanMatchStatus.smartSwap));
      expect(eval.bestMealSlot?.slotId, equals('v2_lunch'));
    });

    test(
        'marks sugary low-protein pastry as outOfPlan instead of swapping high-protein meal',
        () {
      final junkScan = _makeScan(
        mealNameAr: 'دونات بالشوكولاتة',
        mealNameEn: 'Chocolate Glazed Donut',
        calories: 510,
        protein: 6,
        carbs: 62,
        fats: 26,
        items: const [
          ScannedFoodItem(
            nameAr: 'دونات محلى بالشوكولاتة',
            nameEn: 'Chocolate Donut',
            estimatedGrams: 130,
            calories: 510,
            proteinG: 6,
            carbsG: 62,
            fatsG: 26,
          ),
        ],
      );

      final eval = DietPlanMatcherService.evaluate(
        scan: junkScan,
        context: _makeContext(),
      );

      expect(eval.status, equals(PlanMatchStatus.outOfPlan));
      expect(eval.compensationAdviceAr, contains('بروتين'));
      expect(eval.compensationAdviceAr, contains('الدهون'));
    });

    test('returns noPlan cleanly when trainee has no scheduled meal slots', () {
      final eval = DietPlanMatcherService.evaluate(
        scan: _makeScan(),
        context: _makeContext(targetCalories: 0, meals: const []),
      );

      expect(eval.status, equals(PlanMatchStatus.noPlan));
      expect(eval.bestMealSlot, isNull);
    });
  });

  group('DietPlanMatcherService.detectAllergens', () {
    test('normalizes Arabic text and catches declared allergens missed by AI',
        () {
      final scan = _makeScan(
        mealNameAr: 'أصابع دجاج بصوص الفول السوداني والسمسم',
        mealNameEn: 'Chicken Satay with Peanut Sauce',
        allergyWarnings: const [],
        items: const [
          ScannedFoodItem(
            nameAr: 'صوص زبدة الفول السوداني',
            nameEn: 'Peanut butter sauce',
            estimatedGrams: 40,
            calories: 230,
            proteinG: 8,
            carbsG: 9,
            fatsG: 18,
          ),
        ],
      );

      final detected = DietPlanMatcherService.detectAllergens(
        scan: scan,
        rawAllergies: 'فول سوداني، فراولة',
      );

      expect(detected.length, equals(1));
      expect(detected.first, contains('فول سوداني'));

      final eval = DietPlanMatcherService.evaluate(
        scan: scan,
        context: _makeContext(allergies: 'فول سوداني'),
      );
      expect(eval.status, equals(PlanMatchStatus.outOfPlan));
      expect(eval.detectedAllergens, isNotEmpty);
    });

    test('ignores empty or negative allergy strings like لا يوجد / None', () {
      final scan = _makeScan();
      final detected = DietPlanMatcherService.detectAllergens(
        scan: scan,
        rawAllergies: 'لا يوجد، None',
      );
      expect(detected, isEmpty);
    });
  });

  group('FoodScanResult calibration & backward compatibility', () {
    test('toggles quick adjustments idempotently without drift', () {
      final base = _makeScan(
        weight: 350,
        calories: 520,
        protein: 44,
        carbs: 56,
        fats: 12,
        quickAdjustments: const [
          QuickCalibrationAdjustment(
            id: 'extra_oil',
            labelAr: 'إضافة ملعقة زيت (+120 سعرة)',
            deltaWeightG: 14,
            deltaCalories: 120,
            deltaProteinG: 0,
            deltaCarbsG: 0,
            deltaFatsG: 13.5,
          ),
        ],
      );

      final toggledOn = base.applyCalibration(
        quickAdjustments: [base.quickAdjustments.first.copyWith(applied: true)],
      );
      expect(toggledOn.totalCalories, equals(640.0));
      expect(toggledOn.fatsG, equals(25.5));
      expect(toggledOn.estimatedWeightGrams, equals(364.0));

      final toggledOff = toggledOn.applyCalibration(
        quickAdjustments: [
          toggledOn.quickAdjustments.first.copyWith(applied: false),
        ],
      );
      expect(toggledOff.totalCalories, equals(520.0));
      expect(toggledOff.fatsG, equals(12.0));
      expect(toggledOff.estimatedWeightGrams, equals(350.0));
    });

    test('scales individual ingredient grams and recomputes meal totals cleanly',
        () {
      final base = _makeScan(
        quickAdjustments: const [
          QuickCalibrationAdjustment(
            id: 'sauce',
            labelAr: 'إضافة صوص (+60 سعرة)',
            deltaWeightG: 20,
            deltaCalories: 60,
            deltaProteinG: 0,
            deltaCarbsG: 6,
            deltaFatsG: 4,
            applied: true,
          ),
        ],
      );

      // Halve chicken breast 180g -> 90g (calories 300 -> 150, protein 40 -> 20)
      final scaledChicken = base.items[0].scaledToGrams(90);
      expect(scaledChicken.estimatedGrams, equals(90.0));
      expect(scaledChicken.calories, equals(150.0));
      expect(scaledChicken.proteinG, equals(20.0));

      final recalibrated = base.applyCalibration(
        items: [scaledChicken, base.items[1]],
      );
      // Items sum = 150 + 220 = 370 + applied 60 = 430
      expect(recalibrated.totalCalories, equals(430.0));
      expect(recalibrated.proteinG, equals(24.0));
      expect(recalibrated.estimatedWeightGrams, equals(280.0));
    });

    test('supports legacy V1 JSON and Supabase row round-trip', () {
      final legacyJson = {
        'id': 'legacy_99',
        'is_food': true,
        'meal_name_ar': 'كشري مصري',
        'meal_name_en': 'Egyptian Koshari',
        'estimated_weight_grams': 400,
        'total_calories': 620,
        'protein_g': 18,
        'carbs_g': 110,
        'fats_g': 11,
        'fiber_g': 9,
        'sugar_g': 5,
        'health_score': 6,
        'coach_tip_ar': 'قلّل البصل المقلي والصلصة بالزيت.',
        'scanned_at': '2026-12-08T12:00:00.000Z',
        'items': [],
      };

      final parsedLegacy = FoodScanResult.fromJson(legacyJson);
      expect(parsedLegacy.scanMode, equals(ScanMode.plate));
      expect(parsedLegacy.confidenceScore, equals(85));
      expect(parsedLegacy.healthVerdict, equals(HealthVerdict.moderate));

      final supabaseRow = {
        ...parsedLegacy.toSupabaseUpsert('t_1'),
        'adopted_as_meal_id': 'v2_lunch',
        'adopted_as_meal_label': 'الغداء',
        'plan_match_status': 'smart_swap',
      };
      final hydrated = FoodScanResult.fromSupabaseRow(supabaseRow);
      expect(hydrated.isSynced, isTrue);
      expect(hydrated.adoptedAsMealId, equals('v2_lunch'));
      expect(hydrated.adoptedAsMealLabel, equals('الغداء'));
      expect(hydrated.planMatchStatus, equals(PlanMatchStatus.smartSwap));
    });
  });
}
