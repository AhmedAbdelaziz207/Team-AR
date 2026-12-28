import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/verified_egyptian_dishes_catalog.dart';
import 'package:team_ar/features/manage_meals_screen/model/meal_model.dart';

/// Verified per-100g food or drink item in the offline Egyptian/Arab & Sports DB.
class VerifiedFoodEntry {
  final String id;
  final String nameAr;
  final String nameEn;
  final String categoryAr;
  final double defaultServingG;
  final String servingHintAr;
  final double kcalPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatsPer100;
  final double fiberPer100;
  final double sugarPer100;
  final double sodiumMgPer100;
  final bool isDrink;
  final DrinkType? drinkType;
  final ProcessingLevel processingLevel;
  final GlycemicLoadLevel glycemicLoad;

  const VerifiedFoodEntry({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.categoryAr,
    required this.defaultServingG,
    required this.servingHintAr,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.carbsPer100,
    required this.fatsPer100,
    this.fiberPer100 = 0,
    this.sugarPer100 = 0,
    this.sodiumMgPer100 = 40,
    this.isDrink = false,
    this.drinkType,
    this.processingLevel = ProcessingLevel.whole,
    this.glycemicLoad = GlycemicLoadLevel.low,
  });

  ScannedFoodItem toScannedItem(
    double grams, {
    bool isUserAdjusted = false,
  }) {
    final ratio = grams / 100.0;
    final roundedG = round1(grams);
    return ScannedFoodItem(
      nameAr: nameAr,
      nameEn: nameEn,
      estimatedGrams: roundedG,
      weightMinGrams: roundedG,
      weightMaxGrams: roundedG,
      calories: round1(kcalPer100 * ratio),
      proteinG: round1(proteinPer100 * ratio),
      carbsG: round1(carbsPer100 * ratio),
      fatsG: round1(fatsPer100 * ratio),
      saturatedFatG: round1(fatsPer100 * ratio * 0.25),
      fiberG: round1(fiberPer100 * ratio),
      sugarG: round1(sugarPer100 * ratio),
      sodiumMg: round1(sodiumMgPer100 * ratio),
      confidencePct: isUserAdjusted ? 100 : 98,
      confidenceReasonAr: isUserAdjusted
          ? 'تم تحديد الوزن يدوياً'
          : 'قيمة مرجعية من قاعدة الأطعمة الموثّقة',
      isUserAdjusted: isUserAdjusted,
    );
  }

  FoodScanResult toVerifiedScanResult({double? customGrams}) {
    final grams = (customGrams ?? defaultServingG).clamp(1.0, 3000.0);
    final item = toScannedItem(grams);
    final kcal = item.calories;
    final p = item.proteinG;
    final c = item.carbsG;
    final f = item.fatsG;
    final satFat = item.saturatedFatG;
    final fiber = item.fiberG;
    final sugar = item.sugarG;
    final sodium = item.sodiumMg;
    final now = DateTime.now();

    final isPureWater = drinkType == DrinkType.pureWater && kcal <= 1;
    final healthScore = isPureWater
        ? 10
        : processingLevel == ProcessingLevel.ultraProcessed
            ? 4
            : (p >= 18 && sugar <= 8)
                ? 9
                : (sugar > 20 || f > 25)
                    ? 5
                    : 8;

    final verdict = healthScore >= 8
        ? HealthVerdict.ideal
        : healthScore >= 6
            ? HealthVerdict.moderate
            : HealthVerdict.caution;

    return FoodScanResult(
      id: 'vdb_${id}_${now.microsecondsSinceEpoch}',
      isFood: true,
      scanMode: isDrink ? ScanMode.water : ScanMode.plate,
      sourceType: ScanSourceType.verifiedDb,
      mealNameAr: nameAr,
      mealNameEn: nameEn,
      cookingMethodAr: servingHintAr,
      estimatedWeightGrams: item.estimatedGrams,
      weightMinGrams: item.estimatedGrams,
      weightMaxGrams: item.estimatedGrams,
      waterMl: isDrink ? item.estimatedGrams : 0,
      hydrationFactor: drinkType?.defaultHydrationFactor ?? 1.0,
      drinkType: drinkType,
      containerLabelAr: isDrink ? servingHintAr : '',
      fillLevelPct: isDrink ? 100 : 0,
      totalCalories: kcal,
      caloriesMin: kcal,
      caloriesMax: kcal,
      proteinG: p,
      carbsG: c,
      fatsG: f,
      saturatedFatG: satFat,
      fiberG: fiber,
      sugarG: sugar,
      sodiumMg: sodium,
      healthScore: healthScore,
      confidenceScore: 98,
      glycemicLoad: glycemicLoad,
      processingLevel: processingLevel,
      healthVerdict: verdict,
      verdictTitleAr: isPureWater
          ? 'ترطيب مثالي بدون سعرات'
          : (healthScore >= 8
              ? 'خيار رياضي ممتاز من القاعدة الموثّقة'
              : 'مناسب مع مراقبة حجم الحصة'),
      verdictSummaryAr:
          'تم الحساب مباشرةً من جدول القيم الغذائية الموثّق (USDA / المعهد القومي للتغذية) دون استهلاك رصيد الكاميرا.',
      prosAr: [
        if (p >= 20) 'غني بالبروتين (${NutritionFormat.grams(p)})',
        if (fiber >= 4) 'مصدر جيد للألياف (${NutritionFormat.grams(fiber)})',
        if (isPureWater) 'يرفع معدل الترطيب اليومي بـ ${NutritionFormat.volumeMl(grams)}',
      ],
      consAr: [
        if (sugar >= 18) 'سكريات مرتفعة (${NutritionFormat.grams(sugar)})',
        if (f >= 22) 'دهون مرتفعة (${NutritionFormat.grams(f)})',
      ],
      coachTipAr: isPureWater
          ? 'الالتزام بالمياه يرفع الأداء الرياضي والحرق طوال اليوم.'
          : 'يمكنك تعديل الجرامات مباشرةً من قائمة المكونات لمطابقة ميزان المطبخ.',
      quickAdjustments: VerifiedEgyptianDishesCatalog.buildHiddenCalorieChips(
        nameAr,
        isDrink: isDrink,
      ),
      items: [item],
      scannedAt: now,
    );
  }
}

/// Offline curated Arabic/Egyptian & athletic nutrition database (0 AI quota).
class VerifiedArabicFoodDb {
  VerifiedArabicFoodDb._();

  static const List<VerifiedFoodEntry> entries = [
    ..._coreEntries,
    ...VerifiedEgyptianDishesCatalog.entries,
  ];

  static const List<VerifiedFoodEntry> _coreEntries = [
    // Proteins
    VerifiedFoodEntry(id: 'chicken_grilled', nameAr: 'صدر دجاج مشوي (بدون جلد)', nameEn: 'Grilled Chicken Breast', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: '150 جم مطبوخ', kcalPer100: 165, proteinPer100: 31, carbsPer100: 0, fatsPer100: 3.6, sodiumMgPer100: 74),
    VerifiedFoodEntry(id: 'chicken_fried', nameAr: 'بانيه / دجاج مقلي', nameEn: 'Fried Breaded Chicken', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: 'قطعتان متوسطتان', kcalPer100: 265, proteinPer100: 23, carbsPer100: 14, fatsPer100: 13, processingLevel: ProcessingLevel.minimallyProcessed),
    VerifiedFoodEntry(id: 'beef_grilled', nameAr: 'لحم بقري مشوي قليل الدهن', nameEn: 'Lean Grilled Beef', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: '150 جم مطبوخ', kcalPer100: 215, proteinPer100: 27, carbsPer100: 0, fatsPer100: 11),
    VerifiedFoodEntry(id: 'kofta_grilled', nameAr: 'كفتة مشوية', nameEn: 'Grilled Kofta', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: '3 أصابع متوسطة', kcalPer100: 245, proteinPer100: 21, carbsPer100: 3, fatsPer100: 16.5),
    VerifiedFoodEntry(id: 'tilapia_grilled', nameAr: 'سمك بلطي / فيليه مشوي', nameEn: 'Grilled Tilapia Fillet', categoryAr: 'بروتين', defaultServingG: 180, servingHintAr: 'سمكة / فيليه 180 جم', kcalPer100: 128, proteinPer100: 26, carbsPer100: 0, fatsPer100: 2.7),
    VerifiedFoodEntry(id: 'salmon_grilled', nameAr: 'سلمون مشوي', nameEn: 'Grilled Salmon', categoryAr: 'بروتين', defaultServingG: 150, servingHintAr: 'شريحة 150 جم', kcalPer100: 206, proteinPer100: 22, carbsPer100: 0, fatsPer100: 12.4),
    VerifiedFoodEntry(id: 'tuna_water', nameAr: 'تونة مصفاة بالماء', nameEn: 'Tuna in Water (Drained)', categoryAr: 'بروتين', defaultServingG: 120, servingHintAr: 'علبة مصفاة', kcalPer100: 116, proteinPer100: 25.5, carbsPer100: 0, fatsPer100: 1.0, sodiumMgPer100: 320),
    VerifiedFoodEntry(id: 'egg_boiled', nameAr: 'بيض مسلوق', nameEn: 'Boiled Egg', categoryAr: 'بروتين', defaultServingG: 100, servingHintAr: '2 بيضة متوسطة', kcalPer100: 155, proteinPer100: 13, carbsPer100: 1.1, fatsPer100: 11),
    VerifiedFoodEntry(id: 'egg_whites', nameAr: 'بياض بيض مسلوق', nameEn: 'Egg Whites', categoryAr: 'بروتين', defaultServingG: 100, servingHintAr: '3 بياض بيض', kcalPer100: 52, proteinPer100: 11, carbsPer100: 0.7, fatsPer100: 0.2),
    VerifiedFoodEntry(id: 'quraish', nameAr: 'جبنة قريش', nameEn: 'Quraish Cottage Cheese', categoryAr: 'بروتين', defaultServingG: 120, servingHintAr: 'قطعة متوسطة', kcalPer100: 98, proteinPer100: 11.5, carbsPer100: 3.4, fatsPer100: 4.0, sodiumMgPer100: 310),
    VerifiedFoodEntry(id: 'greek_yogurt', nameAr: 'زبادي يوناني سادة', nameEn: 'Plain Greek Yogurt', categoryAr: 'بروتين', defaultServingG: 170, servingHintAr: 'عبوة 170 جم', kcalPer100: 73, proteinPer100: 10, carbsPer100: 3.9, fatsPer100: 1.9, sugarPer100: 3.6),
    VerifiedFoodEntry(id: 'whey_scoop', nameAr: 'سكوب واي بروتين', nameEn: 'Whey Protein Scoop', categoryAr: 'بروتين', defaultServingG: 32, servingHintAr: 'سكوب واحد 32 جم', kcalPer100: 380, proteinPer100: 76, carbsPer100: 9, fatsPer100: 4.5, sugarPer100: 3, processingLevel: ProcessingLevel.minimallyProcessed),

    // Carbs
    VerifiedFoodEntry(id: 'rice_cooked', nameAr: 'أرز أبيض / بسمتي مطبوخ', nameEn: 'Cooked White/Basmati Rice', categoryAr: 'كارب', defaultServingG: 150, servingHintAr: '6–7 ملاعق كبيرة', kcalPer100: 130, proteinPer100: 2.7, carbsPer100: 28, fatsPer100: 0.3, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'pasta_cooked', nameAr: 'مكرونة مسلوقة سادة', nameEn: 'Boiled Pasta', categoryAr: 'كارب', defaultServingG: 150, servingHintAr: 'كوب مطبوخ', kcalPer100: 131, proteinPer100: 5, carbsPer100: 25, fatsPer100: 1.1, fiberPer100: 1.8, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'baladi_bread', nameAr: 'عيش بلدي مصري', nameEn: 'Egyptian Baladi Bread', categoryAr: 'كارب', defaultServingG: 95, servingHintAr: 'رغيف كامل (~95 جم)', kcalPer100: 270, proteinPer100: 9, carbsPer100: 54, fatsPer100: 1.8, fiberPer100: 6.0, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'fino_bread', nameAr: 'رغيف فينو', nameEn: 'Fino Bread Roll', categoryAr: 'كارب', defaultServingG: 60, servingHintAr: 'رغيف متوسط', kcalPer100: 285, proteinPer100: 8.5, carbsPer100: 56, fatsPer100: 3.0, glycemicLoad: GlycemicLoadLevel.high),
    VerifiedFoodEntry(id: 'oats_dry', nameAr: 'شوفان خام (قبل الطهي)', nameEn: 'Dry Rolled Oats', categoryAr: 'كارب', defaultServingG: 50, servingHintAr: '5 ملاعق كبيرة', kcalPer100: 379, proteinPer100: 13.2, carbsPer100: 67.7, fatsPer100: 6.5, fiberPer100: 10.1),
    VerifiedFoodEntry(id: 'sweet_potato', nameAr: 'بطاطا حلوة مشوية', nameEn: 'Roasted Sweet Potato', categoryAr: 'كارب', defaultServingG: 200, servingHintAr: 'ثمرة متوسطة', kcalPer100: 90, proteinPer100: 2.0, carbsPer100: 20.7, fatsPer100: 0.2, fiberPer100: 3.3, sugarPer100: 6.5),
    VerifiedFoodEntry(id: 'potato_boiled', nameAr: 'بطاطس مسلوقة / مشوية', nameEn: 'Boiled Potato', categoryAr: 'كارب', defaultServingG: 200, servingHintAr: 'ثمرة متوسطة', kcalPer100: 87, proteinPer100: 1.9, carbsPer100: 20.1, fatsPer100: 0.1, fiberPer100: 1.8, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'brown_toast', nameAr: 'توست بني / أسمر', nameEn: 'Whole Wheat Toast', categoryAr: 'كارب', defaultServingG: 60, servingHintAr: 'شريحتان', kcalPer100: 247, proteinPer100: 12, carbsPer100: 41, fatsPer100: 3.4, fiberPer100: 6.8),

    // Egyptian & Arab Dishes
    VerifiedFoodEntry(id: 'foul_plain', nameAr: 'فول مدمس سادة (بدون زيت)', nameEn: 'Plain Foul Medames', categoryAr: 'أكلات مصرية', defaultServingG: 150, servingHintAr: 'طبق متوسط', kcalPer100: 112, proteinPer100: 7.6, carbsPer100: 19.5, fatsPer100: 0.5, fiberPer100: 5.4),
    VerifiedFoodEntry(id: 'foul_oil', nameAr: 'فول بالزيت والطحينة', nameEn: 'Foul with Oil & Tahini', categoryAr: 'أكلات مصرية', defaultServingG: 170, servingHintAr: 'طبق متوسط', kcalPer100: 175, proteinPer100: 8.2, carbsPer100: 18, fatsPer100: 7.8, fiberPer100: 5.0),
    VerifiedFoodEntry(id: 'taameya', nameAr: 'طعمية (فلافل مقلية)', nameEn: 'Egyptian Falafel', categoryAr: 'أكلات مصرية', defaultServingG: 80, servingHintAr: 'قرصان متوسطان', kcalPer100: 333, proteinPer100: 13.3, carbsPer100: 31.8, fatsPer100: 17.8, fiberPer100: 4.9, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'koshari', nameAr: 'كشري مصري', nameEn: 'Egyptian Koshari', categoryAr: 'أكلات مصرية', defaultServingG: 380, servingHintAr: 'طبق متوسط', kcalPer100: 162, proteinPer100: 5.2, carbsPer100: 30.5, fatsPer100: 2.3, fiberPer100: 3.0, glycemicLoad: GlycemicLoadLevel.high),
    VerifiedFoodEntry(id: 'mahshi', nameAr: 'محشي ورق عنب / كرنب', nameEn: 'Stuffed Grape Leaves / Cabbage', categoryAr: 'أكلات مصرية', defaultServingG: 200, servingHintAr: '8–10 أصابع', kcalPer100: 145, proteinPer100: 3.1, carbsPer100: 23, fatsPer100: 4.5, fiberPer100: 2.8, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'lentil_soup', nameAr: 'شوربة عدس', nameEn: 'Egyptian Lentil Soup', categoryAr: 'أكلات مصرية', defaultServingG: 250, servingHintAr: 'طبق شوربة', kcalPer100: 78, proteinPer100: 4.8, carbsPer100: 12.5, fatsPer100: 1.0, fiberPer100: 3.2),
    VerifiedFoodEntry(id: 'shawarma_ch', nameAr: 'ساندوتش شاورما فراخ سوري', nameEn: 'Chicken Shawarma Wrap', categoryAr: 'أكلات مصرية', defaultServingG: 240, servingHintAr: 'ساندوتش وسط', kcalPer100: 225, proteinPer100: 12.5, carbsPer100: 21, fatsPer100: 10, glycemicLoad: GlycemicLoadLevel.medium, processingLevel: ProcessingLevel.minimallyProcessed),
    VerifiedFoodEntry(id: 'green_salad', nameAr: 'سلطة خضراء بلدي (بدون زيت)', nameEn: 'Fresh Green Salad', categoryAr: 'أكلات مصرية', defaultServingG: 150, servingHintAr: 'طبق سلطة', kcalPer100: 22, proteinPer100: 1.2, carbsPer100: 4.0, fatsPer100: 0.2, fiberPer100: 2.0),

    // Healthy Fats, Fruit & Extras
    VerifiedFoodEntry(id: 'olive_oil', nameAr: 'ملعقة زيت زيتون / زيت طهي', nameEn: 'Olive / Cooking Oil', categoryAr: 'دهون وإضافات', defaultServingG: 14, servingHintAr: 'ملعقة كبيرة (14 جم)', kcalPer100: 884, proteinPer100: 0, carbsPer100: 0, fatsPer100: 100),
    VerifiedFoodEntry(id: 'tahini', nameAr: 'طحينة', nameEn: 'Tahini Paste', categoryAr: 'دهون وإضافات', defaultServingG: 15, servingHintAr: 'ملعقة كبيرة', kcalPer100: 595, proteinPer100: 17, carbsPer100: 21, fatsPer100: 53.8, fiberPer100: 9.3),
    VerifiedFoodEntry(id: 'peanut_butter', nameAr: 'زبدة فول سوداني طبيعية', nameEn: 'Natural Peanut Butter', categoryAr: 'دهون وإضافات', defaultServingG: 16, servingHintAr: 'ملعقة كبيرة', kcalPer100: 588, proteinPer100: 25, carbsPer100: 20, fatsPer100: 50, fiberPer100: 6, sugarPer100: 6),
    VerifiedFoodEntry(id: 'almonds', nameAr: 'لوز نيء', nameEn: 'Raw Almonds', categoryAr: 'دهون وإضافات', defaultServingG: 20, servingHintAr: 'حفنة صغيرة (~16 حبة)', kcalPer100: 579, proteinPer100: 21.2, carbsPer100: 21.6, fatsPer100: 49.9, fiberPer100: 12.5),
    VerifiedFoodEntry(id: 'banana', nameAr: 'موز', nameEn: 'Banana', categoryAr: 'فواكه وسناك', defaultServingG: 118, servingHintAr: 'ثمرة متوسطة', kcalPer100: 89, proteinPer100: 1.1, carbsPer100: 22.8, fatsPer100: 0.3, fiberPer100: 2.6, sugarPer100: 12.2, glycemicLoad: GlycemicLoadLevel.medium),
    VerifiedFoodEntry(id: 'apple', nameAr: 'تفاح', nameEn: 'Apple', categoryAr: 'فواكه وسناك', defaultServingG: 180, servingHintAr: 'ثمرة متوسطة', kcalPer100: 52, proteinPer100: 0.3, carbsPer100: 13.8, fatsPer100: 0.2, fiberPer100: 2.4, sugarPer100: 10.4),
    VerifiedFoodEntry(id: 'dates', nameAr: 'تمر (بلح)', nameEn: 'Dates', categoryAr: 'فواكه وسناك', defaultServingG: 30, servingHintAr: '3 تمرات', kcalPer100: 282, proteinPer100: 2.5, carbsPer100: 75, fatsPer100: 0.4, fiberPer100: 8.0, sugarPer100: 63.4, glycemicLoad: GlycemicLoadLevel.high),

    // Water & Drinks
    VerifiedFoodEntry(id: 'water_glass', nameAr: 'كوب مياه نقي', nameEn: 'Glass of Pure Water', categoryAr: 'مياه ومشروبات', defaultServingG: 250, servingHintAr: 'كوب 250 مل', kcalPer100: 0, proteinPer100: 0, carbsPer100: 0, fatsPer100: 0, isDrink: true, drinkType: DrinkType.pureWater),
    VerifiedFoodEntry(id: 'water_bottle_600', nameAr: 'زجاجة مياه صغيرة (600 مل)', nameEn: 'Small Water Bottle (600ml)', categoryAr: 'مياه ومشروبات', defaultServingG: 600, servingHintAr: 'زجاجة 600 مل', kcalPer100: 0, proteinPer100: 0, carbsPer100: 0, fatsPer100: 0, isDrink: true, drinkType: DrinkType.pureWater),
    VerifiedFoodEntry(id: 'water_bottle_1500', nameAr: 'زجاجة مياه كبيرة (1.5 لتر)', nameEn: 'Large Water Bottle (1.5L)', categoryAr: 'مياه ومشروبات', defaultServingG: 1500, servingHintAr: 'زجاجة 1.5 لتر', kcalPer100: 0, proteinPer100: 0, carbsPer100: 0, fatsPer100: 0, isDrink: true, drinkType: DrinkType.pureWater),
    VerifiedFoodEntry(id: 'milk_lowfat', nameAr: 'حليب قليل الدسم', nameEn: 'Low-Fat Milk', categoryAr: 'مياه ومشروبات', defaultServingG: 250, servingHintAr: 'كوب 250 مل', kcalPer100: 42, proteinPer100: 3.4, carbsPer100: 5.0, fatsPer100: 1.0, sugarPer100: 5.0, isDrink: true, drinkType: DrinkType.milk),
    VerifiedFoodEntry(id: 'black_coffee', nameAr: 'قهوة سادة / أمريكانو بدون سكر', nameEn: 'Black Coffee (No Sugar)', categoryAr: 'مياه ومشروبات', defaultServingG: 200, servingHintAr: 'كوب 200 مل', kcalPer100: 2, proteinPer100: 0.1, carbsPer100: 0, fatsPer100: 0, isDrink: true, drinkType: DrinkType.coffeeTea),
    VerifiedFoodEntry(id: 'iced_latte', nameAr: 'لاتيه / نسكافيه بالحليب', nameEn: 'Milk Latte / Coffee', categoryAr: 'مياه ومشروبات', defaultServingG: 300, servingHintAr: 'كوب 300 مل', kcalPer100: 45, proteinPer100: 2.5, carbsPer100: 4.8, fatsPer100: 1.6, sugarPer100: 4.5, isDrink: true, drinkType: DrinkType.coffeeTea),
    VerifiedFoodEntry(id: 'whey_shake', nameAr: 'شيكر واي بروتين بالماء', nameEn: 'Whey Protein Shake (Water)', categoryAr: 'مياه ومشروبات', defaultServingG: 350, servingHintAr: 'شيكر 350 مل + سكوب', kcalPer100: 35, proteinPer100: 7.0, carbsPer100: 0.9, fatsPer100: 0.4, isDrink: true, drinkType: DrinkType.proteinShake),
    VerifiedFoodEntry(id: 'orange_juice', nameAr: 'عصير برتقال طبيعي', nameEn: 'Fresh Orange Juice', categoryAr: 'مياه ومشروبات', defaultServingG: 250, servingHintAr: 'كوب 250 مل', kcalPer100: 45, proteinPer100: 0.7, carbsPer100: 10.4, fatsPer100: 0.2, sugarPer100: 8.4, isDrink: true, drinkType: DrinkType.juiceSoda, glycemicLoad: GlycemicLoadLevel.medium),
  ];

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .trim();

  /// Instant local search blending the verified DB with optional Team-AR coach catalog.
  static List<VerifiedFoodEntry> search(
    String query, {
    String? categoryAr,
    List<DietMealModel> coachCatalog = const [],
  }) {
    final all = <VerifiedFoodEntry>[
      ...entries,
      for (final m in coachCatalog)
        if ((m.arabicName?.trim().isNotEmpty ?? false) ||
            (m.name?.trim().isNotEmpty ?? false))
          _fromCoachMeal(m),
    ];

    final q = _norm(query);
    return all.where((item) {
      if (categoryAr != null &&
          categoryAr.isNotEmpty &&
          item.categoryAr != categoryAr) {
        return false;
      }
      if (q.isEmpty) return true;
      return _norm(item.nameAr).contains(q) ||
          _norm(item.nameEn).contains(q) ||
          _norm(item.categoryAr).contains(q);
    }).toList();
  }

  static VerifiedFoodEntry _fromCoachMeal(DietMealModel m) {
    final grams = (m.numOfGrams != null && m.numOfGrams! > 0)
        ? m.numOfGrams!
        : 100.0;
    final factor = 100.0 / grams;
    return VerifiedFoodEntry(
      id: 'coach_${m.id ?? m.name}',
      nameAr: (m.arabicName?.trim().isNotEmpty ?? false)
          ? m.arabicName!.trim()
          : (m.name?.trim() ?? 'وجبة الكابتن'),
      nameEn: m.name?.trim() ?? '',
      categoryAr: 'كتالوج Team-AR',
      defaultServingG: grams,
      servingHintAr: '${grams.round()} جم (كتالوج الكابتن)',
      kcalPer100: round1((m.numOfCalories ?? 0) * factor),
      proteinPer100: round1((m.numOfProtein ?? 0) * factor),
      carbsPer100: round1((m.numOfCarbs ?? 0) * factor),
      fatsPer100: round1((m.numOfFats ?? 0) * factor),
    );
  }
}
