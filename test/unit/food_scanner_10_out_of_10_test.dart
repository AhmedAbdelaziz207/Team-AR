import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_context_reconciler.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_local_store.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Single Source of Truth & Unified Units', () {
    test('legacy JSON migrates fiber (11.5) & sat fat (2.2) into items with exact sums', () {
      final legacy = {
        'id': 'leg_sot_1',
        'is_food': true,
        'scan_mode': 'plate',
        'meal_name_ar': 'كشري مع سلطة',
        'meal_name_en': 'Koshari with Salad',
        'estimated_weight_grams': 450,
        'total_calories': 670,
        'protein_g': 22,
        'carbs_g': 115,
        'fats_g': 14,
        'fiber_g': 11.5,
        'saturated_fat_g': 2.2,
        'sugar_g': 8.4,
        'sodium_mg': 620,
        'health_score': 7,
        'confidence_score': 82,
        'coach_tip_ar': 'قلّل البصل المقلي.',
        'scanned_at': '2026-12-28T10:00:00.000Z',
        'items': [
          {
            'name_ar': 'كشري مطبوخ',
            'name_en': 'Cooked Koshari',
            'estimated_grams': 350,
            'calories': 620,
            'protein_g': 20,
            'carbs_g': 107,
            'fats_g': 13,
          },
          {
            'name_ar': 'سلطة خضراء',
            'name_en': 'Green Salad',
            'estimated_grams': 100,
            'calories': 50,
            'protein_g': 2,
            'carbs_g': 8,
            'fats_g': 1,
          },
        ],
      };

      final parsed = FoodScanResult.fromJson(legacy);
      final sumFib = parsed.items.fold<double>(0, (s, i) => s + i.fiberG);
      final sumSat = parsed.items.fold<double>(0, (s, i) => s + i.saturatedFatG);
      final sumSug = parsed.items.fold<double>(0, (s, i) => s + i.sugarG);
      final sumSod = parsed.items.fold<double>(0, (s, i) => s + i.sodiumMg);
      final sumCal = parsed.items.fold<double>(0, (s, i) => s + i.calories);
      final sumCalMin = parsed.items.fold<double>(0, (s, i) => s + i.caloriesMin);
      final sumCalMax = parsed.items.fold<double>(0, (s, i) => s + i.caloriesMax);

      expect(parsed.fiberG, closeTo(11.5, 0.05));
      expect(sumFib, closeTo(parsed.fiberG, 0.05));
      expect(parsed.saturatedFatG, closeTo(2.2, 0.05));
      expect(sumSat, closeTo(parsed.saturatedFatG, 0.05));
      expect(sumSug, closeTo(parsed.sugarG, 0.05));
      expect(sumSod, closeTo(parsed.sodiumMg, 0.5));
      expect(sumCal, closeTo(parsed.totalCalories, 0.05));
      expect(sumCalMin, closeTo(parsed.effectiveCaloriesMin, 0.05));
      expect(sumCalMax, closeTo(parsed.effectiveCaloriesMax, 0.05));
      expect(parsed.hasCalorieRange, isTrue);

      // Unified display strings match everywhere (no 12g vs 11.5 جم or 2g vs 2.2 جم).
      expect(NutritionFormat.grams(parsed.fiberG), equals('11.5 جم'));
      expect(NutritionFormat.grams(parsed.saturatedFatG), equals('2.2 جم'));
      expect(NutritionFormat.grams(12.0), equals('12 جم'));
      expect(NutritionFormat.mg(parsed.sodiumMg), equals('620 ملجم'));
    });

    test('container size scaling adjusts only unedited items and updates calorie range', () {
      final scan = FoodScanResult(
        id: 'cont_1',
        isFood: true,
        mealNameAr: 'أرز مع فراخ مشوية',
        mealNameEn: 'Rice & Grilled Chicken',
        estimatedWeightGrams: 350,
        totalCalories: 510,
        proteinG: 50,
        carbsG: 56,
        fatsG: 6,
        fiberG: 2,
        sugarG: 0,
        healthScore: 9,
        coachTipAr: 'ممتاز.',
        items: const [
          ScannedFoodItem(
            nameAr: 'صدر دجاج مشوي',
            nameEn: 'Chicken Breast',
            estimatedGrams: 150,
            calories: 250,
            proteinG: 45,
            carbsG: 0,
            fatsG: 5,
            confidencePct: 92,
            confidenceReasonAr: 'واضح بصرياً',
            isUserAdjusted: true,
          ),
          ScannedFoodItem(
            nameAr: 'أرز أبيض مطبوخ',
            nameEn: 'Cooked Rice',
            estimatedGrams: 200,
            calories: 260,
            proteinG: 5,
            carbsG: 56,
            fatsG: 1,
            confidencePct: 68,
            confidenceReasonAr: 'وعاء عميق يخفي الكمية',
          ),
        ],
        scannedAt: DateTime(2026, 12, 28, 13, 0),
      ).withRecomputedTotals();

      expect(scan.confidenceSummaryAr, contains('أرز'));
      final scaled = FoodScanContextReconciler.rescaleForContainer(
        scan,
        ContainerSizeHint.takeoutBox,
      );

      // User-adjusted chicken stays 150g; unedited rice scales by 1.25x -> 250g!
      expect(scaled.items[0].estimatedGrams, equals(150.0));
      expect(scaled.items[1].estimatedGrams, equals(250.0));
      expect(scaled.estimatedWeightGrams, equals(400.0));
      expect(scaled.totalCalories, closeTo(250 + 325, 0.5));
      expect(scaled.hasCalorieRange, isTrue);
    });

    test('quick adjustment updates fiber and saturated fat deltas cleanly', () {
      final scan = FoodScanResult(
        id: 'adj_1',
        isFood: true,
        mealNameAr: 'فول مدمس',
        mealNameEn: 'Foul',
        estimatedWeightGrams: 200,
        totalCalories: 224,
        proteinG: 15,
        carbsG: 39,
        fatsG: 1,
        fiberG: 10.8,
        saturatedFatG: 0.2,
        sugarG: 1,
        healthScore: 8,
        coachTipAr: 'صحي.',
        quickAdjustments: const [
          QuickCalibrationAdjustment(
            id: 'ghee_1tbsp',
            labelAr: '+ ملعقة سمن (+124 سعرة)',
            deltaWeightG: 14,
            deltaCalories: 124,
            deltaProteinG: 0,
            deltaCarbsG: 0,
            deltaFatsG: 14,
            deltaSaturatedFatG: 8.5,
          ),
        ],
        items: const [
          ScannedFoodItem(
            nameAr: 'فول سادة',
            nameEn: 'Plain Foul',
            estimatedGrams: 200,
            calories: 224,
            proteinG: 15,
            carbsG: 39,
            fatsG: 1,
            fiberG: 10.8,
            saturatedFatG: 0.2,
            sugarG: 1,
          ),
        ],
        scannedAt: DateTime(2026, 12, 28, 9, 0),
      ).withRecomputedTotals();

      final withGhee = FoodScanContextReconciler.toggleQuickAdjustmentOnBase(
        scan,
        'ghee_1tbsp',
      );
      expect(withGhee.totalCalories, equals(348.0));
      expect(withGhee.saturatedFatG, equals(8.7));
      expect(withGhee.fiberG, equals(10.8));

      final reverted = FoodScanContextReconciler.toggleQuickAdjustmentOnBase(
        withGhee,
        'ghee_1tbsp',
      );
      expect(reverted.totalCalories, equals(224.0));
      expect(reverted.saturatedFatG, equals(0.2));
    });
  });

  group('Persistence, No Duplicates & Usual Portion Memory', () {
    test('saved meals survive restart with zero duplicates', () async {
      final store1 = FoodScanLocalStore();
      const key = '${FoodScanLocalStore.historyPrefPrefix}u_100';
      final meal = FoodScanResult(
        id: 'meal_persist_1',
        isFood: true,
        mealNameAr: 'فراخ مشوية وأرز',
        mealNameEn: 'Grilled Chicken & Rice',
        estimatedWeightGrams: 350,
        totalCalories: 520,
        proteinG: 50,
        carbsG: 56,
        fatsG: 6,
        fiberG: 2,
        sugarG: 0,
        healthScore: 9,
        coachTipAr: 'ممتاز.',
        items: const [],
        scannedAt: DateTime(2026, 12, 28, 12, 0),
      );

      // Simulate repeated save of the same meal ID (idempotent dedup).
      final list = <FoodScanResult>[meal, meal, meal.copyWith(totalCalories: 530)];
      final merged = store1.mergeLocalAndCloud(local: [meal], cloud: list);
      await store1.writeList(key, merged);

      // Simulate full app restart with brand-new store instance.
      final store2 = FoodScanLocalStore();
      final reloaded = await store2.readList(key);

      expect(reloaded.length, equals(1));
      expect(reloaded.first.id, equals('meal_persist_1'));
      expect(reloaded.first.totalCalories, equals(530));
    });

    test('UsualPortionStore remembers calibrated portion across restart with Arabic normalization', () async {
      final writer = UsualPortionStore();
      await writer.recordPortions(
        userId: 'u_200',
        items: [(nameAr: 'أرز أبيض مطبوخ', grams: 185)],
      );

      // Simulate restart with fresh store instance.
      final reader = UsualPortionStore();
      final loaded = await reader.load('u_200');
      final found = UsualPortionStore.findFor(loaded, 'ارز ابيض مطبوخ');

      expect(found, isNotNull);
      expect(found!.grams, equals(185.0));
      expect(found.count, equals(1));
    });
  });
}
