import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_context_reconciler.dart';

/// Deterministic offline benchmark over 20 kitchen-weighed Egyptian & athletic meals.
/// Simulates realistic VLM visual underestimation (especially on deep bowls,
/// takeout boxes, and large plates) and verifies our container-size correction
/// + per-ingredient asymmetric calorie range engine.
///
/// NOTE: This is an offline deterministic simulation over 20 weighed meal specs
/// (NOT live physical camera images). Physical photo QA on real plates remains
/// recommended once the release build is deployed.
class _WeighedMealCase {
  final String name;
  final double trueKcal;
  final ContainerSizeHint trueContainer;
  final List<ScannedFoodItem> rawVlmItems;

  const _WeighedMealCase({
    required this.name,
    required this.trueKcal,
    required this.trueContainer,
    required this.rawVlmItems,
  });
}

List<_WeighedMealCase> _build20WeighedMeals() => const [
      _WeighedMealCase(
        name: '1. كشري مصري (علبة وسط)',
        trueKcal: 670,
        trueContainer: ContainerSizeHint.takeoutBox,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'كشري مشكل', nameEn: 'Koshari', estimatedGrams: 300, calories: 486, proteinG: 16, carbsG: 90, fatsG: 7, confidencePct: 62),
          ScannedFoodItem(nameAr: 'صلصة وبصل مقلي', nameEn: 'Sauce & Fried Onion', estimatedGrams: 40, calories: 72, proteinG: 1, carbsG: 8, fatsG: 4, confidencePct: 58),
        ],
      ),
      _WeighedMealCase(
        name: '2. فراخ مشوية 200جم + أرز 220جم',
        trueKcal: 616,
        trueContainer: ContainerSizeHint.largePlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'صدر دجاج مشوي', nameEn: 'Chicken', estimatedGrams: 165, calories: 272, proteinG: 51, carbsG: 0, fatsG: 6, confidencePct: 86),
          ScannedFoodItem(nameAr: 'أرز أبيض مطبوخ', nameEn: 'Rice', estimatedGrams: 180, calories: 234, proteinG: 4.9, carbsG: 50, fatsG: 0.5, confidencePct: 72),
        ],
      ),
      _WeighedMealCase(
        name: '3. فول بالزيت 220جم + رغيف بلدي',
        trueKcal: 640,
        trueContainer: ContainerSizeHint.deepBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'فول بالزيت', nameEn: 'Foul Oil', estimatedGrams: 180, calories: 315, proteinG: 14.8, carbsG: 32, fatsG: 14, confidencePct: 65),
          ScannedFoodItem(nameAr: 'عيش بلدي', nameEn: 'Baladi Bread', estimatedGrams: 85, calories: 230, proteinG: 7.7, carbsG: 46, fatsG: 1.5, confidencePct: 88),
        ],
      ),
      _WeighedMealCase(
        name: '4. 3 أقراص طعمية + سلطة',
        trueKcal: 390,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'طعمية مقلية', nameEn: 'Taameya', estimatedGrams: 105, calories: 350, proteinG: 14, carbsG: 33, fatsG: 18.7, confidencePct: 78),
          ScannedFoodItem(nameAr: 'سلطة خضراء', nameEn: 'Salad', estimatedGrams: 120, calories: 26, proteinG: 1.4, carbsG: 4.8, fatsG: 0.2, confidencePct: 90),
        ],
      ),
      _WeighedMealCase(
        name: '5. جبنة قريش 180جم + زيت زيتون + نصف رغيف',
        trueKcal: 350,
        trueContainer: ContainerSizeHint.smallBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'جبنة قريش', nameEn: 'Quraish', estimatedGrams: 200, calories: 196, proteinG: 23, carbsG: 6.8, fatsG: 8, confidencePct: 74),
          ScannedFoodItem(nameAr: 'عيش بلدي', nameEn: 'Baladi Bread', estimatedGrams: 55, calories: 148, proteinG: 5, carbsG: 29.7, fatsG: 1, confidencePct: 86),
        ],
      ),
      _WeighedMealCase(
        name: '6. مكرونة بشاميل قطعة كبيرة',
        trueKcal: 580,
        trueContainer: ContainerSizeHint.largePlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'مكرونة بشاميل', nameEn: 'Bechamel', estimatedGrams: 220, calories: 473, proteinG: 20, carbsG: 47, fatsG: 22, confidencePct: 60),
        ],
      ),
      _WeighedMealCase(
        name: '7. كفتة مشوية 180جم + طحينة',
        trueKcal: 540,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'كفتة مشوية', nameEn: 'Kofta', estimatedGrams: 170, calories: 416, proteinG: 35.7, carbsG: 5, fatsG: 28, confidencePct: 82),
          ScannedFoodItem(nameAr: 'طحينة', nameEn: 'Tahini', estimatedGrams: 18, calories: 107, proteinG: 3, carbsG: 3.8, fatsG: 9.7, confidencePct: 62),
        ],
      ),
      _WeighedMealCase(
        name: '8. تونة مصفاة 130جم + بطاطس مسلوقة 220جم',
        trueKcal: 342,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'تونة مصفاة', nameEn: 'Tuna', estimatedGrams: 120, calories: 139, proteinG: 30.6, carbsG: 0, fatsG: 1.2, confidencePct: 84),
          ScannedFoodItem(nameAr: 'بطاطس مسلوقة', nameEn: 'Boiled Potato', estimatedGrams: 200, calories: 174, proteinG: 3.8, carbsG: 40.2, fatsG: 0.2, confidencePct: 80),
        ],
      ),
      _WeighedMealCase(
        name: '9. شكشوكة 3 بيض + عيش بلدي',
        trueKcal: 525,
        trueContainer: ContainerSizeHint.deepBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'شكشوكة', nameEn: 'Shakshuka', estimatedGrams: 200, calories: 264, proteinG: 17, carbsG: 11.6, fatsG: 16.8, confidencePct: 70),
          ScannedFoodItem(nameAr: 'عيش بلدي', nameEn: 'Baladi Bread', estimatedGrams: 80, calories: 216, proteinG: 7.2, carbsG: 43.2, fatsG: 1.4, confidencePct: 86),
        ],
      ),
      _WeighedMealCase(
        name: '10. ساندوتش شاورما فراخ سوري',
        trueKcal: 580,
        trueContainer: ContainerSizeHint.takeoutBox,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'شاورما فراخ', nameEn: 'Shawarma', estimatedGrams: 210, calories: 472, proteinG: 26, carbsG: 44, fatsG: 21, confidencePct: 64),
        ],
      ),
      _WeighedMealCase(
        name: '11. ملوخية + أرز بالشعرية + فراخ',
        trueKcal: 690,
        trueContainer: ContainerSizeHint.largePlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'ملوخية', nameEn: 'Molokhia', estimatedGrams: 180, calories: 104, proteinG: 5.6, carbsG: 10, fatsG: 4.7, confidencePct: 66),
          ScannedFoodItem(nameAr: 'أرز بالشعرية', nameEn: 'Rice', estimatedGrams: 150, calories: 243, proteinG: 4.8, carbsG: 45.8, fatsG: 4.7, confidencePct: 70),
          ScannedFoodItem(nameAr: 'فراخ مشوية', nameEn: 'Chicken', estimatedGrams: 140, calories: 231, proteinG: 43, carbsG: 0, fatsG: 5, confidencePct: 85),
        ],
      ),
      _WeighedMealCase(
        name: '12. محشي مشكل 10 أصابع',
        trueKcal: 430,
        trueContainer: ContainerSizeHint.deepBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'محشي مشكل', nameEn: 'Mahshi', estimatedGrams: 240, calories: 348, proteinG: 7.4, carbsG: 55, fatsG: 10.8, confidencePct: 64),
        ],
      ),
      _WeighedMealCase(
        name: '13. رغيف حواوشي مصري',
        trueKcal: 600,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'حواوشي بلدي', nameEn: 'Hawawshi', estimatedGrams: 210, calories: 571, proteinG: 29, carbsG: 57.7, fatsG: 25.2, confidencePct: 72),
        ],
      ),
      _WeighedMealCase(
        name: '14. 3 بيض مسلوق + 2 توست بني',
        trueKcal: 382,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'بيض مسلوق', nameEn: 'Boiled Eggs', estimatedGrams: 150, calories: 233, proteinG: 19.5, carbsG: 1.6, fatsG: 16.5, confidencePct: 93),
          ScannedFoodItem(nameAr: 'توست بني', nameEn: 'Brown Toast', estimatedGrams: 60, calories: 148, proteinG: 7.2, carbsG: 24.6, fatsG: 2, confidencePct: 90),
        ],
      ),
      _WeighedMealCase(
        name: '15. سمك بلطي مشوي + أرز صيادية',
        trueKcal: 530,
        trueContainer: ContainerSizeHint.largePlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'بلطي مشوي', nameEn: 'Tilapia', estimatedGrams: 160, calories: 205, proteinG: 41.6, carbsG: 0, fatsG: 4.3, confidencePct: 80),
          ScannedFoodItem(nameAr: 'أرز صيادية', nameEn: 'Sayadia Rice', estimatedGrams: 150, calories: 252, proteinG: 4.6, carbsG: 46.5, fatsG: 5.4, confidencePct: 70),
        ],
      ),
      _WeighedMealCase(
        name: '16. شوربة عدس سلطانية + نصف رغيف',
        trueKcal: 365,
        trueContainer: ContainerSizeHint.deepBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'شوربة عدس', nameEn: 'Lentil Soup', estimatedGrams: 220, calories: 172, proteinG: 10.6, carbsG: 27.5, fatsG: 2.2, confidencePct: 68),
          ScannedFoodItem(nameAr: 'عيش بلدي', nameEn: 'Baladi Bread', estimatedGrams: 45, calories: 122, proteinG: 4, carbsG: 24, fatsG: 0.8, confidencePct: 85),
        ],
      ),
      _WeighedMealCase(
        name: '17. زبادي يوناني + موز + 3 تمر',
        trueKcal: 315,
        trueContainer: ContainerSizeHint.smallBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'زبادي يوناني', nameEn: 'Greek Yogurt', estimatedGrams: 200, calories: 146, proteinG: 20, carbsG: 7.8, fatsG: 3.8, confidencePct: 82),
          ScannedFoodItem(nameAr: 'موزة', nameEn: 'Banana', estimatedGrams: 135, calories: 120, proteinG: 1.5, carbsG: 30.8, fatsG: 0.4, confidencePct: 90),
          ScannedFoodItem(nameAr: 'تمر', nameEn: 'Dates', estimatedGrams: 35, calories: 99, proteinG: 0.9, carbsG: 26, fatsG: 0.1, confidencePct: 88),
        ],
      ),
      _WeighedMealCase(
        name: '18. كبدة إسكندراني + رغيف فينو',
        trueKcal: 485,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'كبدة إسكندراني', nameEn: 'Beef Liver', estimatedGrams: 155, calories: 302, proteinG: 37, carbsG: 7, fatsG: 13.6, confidencePct: 72),
          ScannedFoodItem(nameAr: 'عيش فينو', nameEn: 'Fino Bread', estimatedGrams: 60, calories: 171, proteinG: 5.1, carbsG: 33.6, fatsG: 1.8, confidencePct: 88),
        ],
      ),
      _WeighedMealCase(
        name: '19. بانيه إيرفراير + بطاطس إيرفراير',
        trueKcal: 535,
        trueContainer: ContainerSizeHint.mediumPlate,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'بانيه إيرفراير', nameEn: 'Air-Fried Pane', estimatedGrams: 150, calories: 308, proteinG: 37.5, carbsG: 20, fatsG: 8, confidencePct: 78),
          ScannedFoodItem(nameAr: 'بطاطس إيرفراير', nameEn: 'Air-Fried Fries', estimatedGrams: 145, calories: 220, proteinG: 4, carbsG: 45, fatsG: 3, confidencePct: 76),
        ],
      ),
      _WeighedMealCase(
        name: '20. شوفان 60جم + واي بروتين + حليب',
        trueKcal: 454,
        trueContainer: ContainerSizeHint.smallBowl,
        rawVlmItems: [
          ScannedFoodItem(nameAr: 'شوفان مطبوخ', nameEn: 'Oats', estimatedGrams: 280, calories: 260, proteinG: 9, carbsG: 44, fatsG: 5, confidencePct: 68),
          ScannedFoodItem(nameAr: 'واي بروتين', nameEn: 'Whey', estimatedGrams: 35, calories: 133, proteinG: 26, carbsG: 3, fatsG: 1.5, confidencePct: 86),
          ScannedFoodItem(nameAr: 'حليب قليل الدسم', nameEn: 'Low-Fat Milk', estimatedGrams: 260, calories: 109, proteinG: 8.8, carbsG: 13, fatsG: 2.6, confidencePct: 78),
        ],
      ),
    ];

void main() {
  test('20 weighed meals deterministic benchmark: median error <= 15% and strong range coverage', () {
    final cases = _build20WeighedMeals();
    final errorsPct = <double>[];
    final rawErrorsPct = <double>[];
    int inRangeCount = 0;

    final buf = StringBuffer()
      ..writeln('| Meal | Container | True kcal | Raw est | Calibrated | Range | Err % | In Range |')
      ..writeln('| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |');

    for (final c in cases) {
      final raw = FoodScanResult(
        id: c.name,
        isFood: true,
        mealNameAr: c.name,
        mealNameEn: c.name,
        estimatedWeightGrams: 0,
        totalCalories: 0,
        proteinG: 0,
        carbsG: 0,
        fatsG: 0,
        fiberG: 0,
        sugarG: 0,
        healthScore: 7,
        coachTipAr: '',
        items: c.rawVlmItems,
        scannedAt: DateTime(2026, 12, 28, 12, 0),
      ).withRecomputedTotals();

      final calibrated = FoodScanContextReconciler.rescaleForContainer(
        raw,
        c.trueContainer,
      );

      final rawErr = ((raw.totalCalories - c.trueKcal).abs() / c.trueKcal) * 100;
      final err = ((calibrated.totalCalories - c.trueKcal).abs() / c.trueKcal) * 100;
      final inRange = c.trueKcal >= calibrated.effectiveCaloriesMin &&
          c.trueKcal <= calibrated.effectiveCaloriesMax;

      rawErrorsPct.add(rawErr);
      errorsPct.add(err);
      if (inRange) inRangeCount++;

      buf.writeln(
        '| ${c.name} | ${c.trueContainer.labelAr} | ${c.trueKcal.round()} | '
        '${raw.totalCalories.round()} | ${calibrated.totalCalories.round()} | '
        '${calibrated.effectiveCaloriesMin.round()}–${calibrated.effectiveCaloriesMax.round()} | '
        '${err.toStringAsFixed(1)}% | ${inRange ? 'YES' : 'NO'} |',
      );
    }

    final sortedRaw = [...rawErrorsPct]..sort();
    final sorted = [...errorsPct]..sort();
    final rawMedian = (sortedRaw[9] + sortedRaw[10]) / 2;
    final median = (sorted[9] + sorted[10]) / 2;
    final coverage = (inRangeCount / cases.length) * 100;

    stdout.writeln('\n=== 20-Meal Deterministic Benchmark ===');
    stdout.writeln(buf.toString());
    stdout.writeln('Raw VLM Median Abs Error: ${rawMedian.toStringAsFixed(1)}%');
    stdout.writeln('With Container Anchor Median Abs Error: ${median.toStringAsFixed(1)}%');
    stdout.writeln('True kcal inside range: $inRangeCount/${cases.length} (${coverage.toStringAsFixed(0)}%)');

    expect(median, lessThanOrEqualTo(15.0));
    expect(coverage, greaterThanOrEqualTo(80.0));
  });
}
