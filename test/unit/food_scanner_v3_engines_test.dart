import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/chat/services/coach_ai_copilot_service.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/barcode_nutrition_service.dart';
import 'package:team_ar/features/food_scanner/services/food_ai_learning_service.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_context_reconciler.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import 'package:team_ar/features/food_scanner/services/image_quality_precheck_service.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';

void main() {
  group('VerifiedArabicFoodDb (Zero-AI Egyptian & Athletic DB)', () {
    test('normalizes Arabic hamza/taa-marbouta and returns exact verified macros', () {
      final riceResults = VerifiedArabicFoodDb.search('ارز');
      expect(riceResults, isNotEmpty);
      final rice = riceResults.first;
      final scan = rice.toVerifiedScanResult(customGrams: 200);

      expect(scan.sourceType, equals(ScanSourceType.verifiedDb));
      expect(scan.confidenceScore, equals(98));
      expect(scan.totalCalories, closeTo(260, 0.5));
      expect(scan.carbsG, closeTo(56, 0.5));
    });

    test('produces pure water hydration result with zero calories', () {
      final water = VerifiedArabicFoodDb.entries
          .firstWhere((e) => e.id == 'water_bottle_600');
      final scan = water.toVerifiedScanResult();

      expect(scan.scanMode, equals(ScanMode.water));
      expect(scan.isPureWater, isTrue);
      expect(scan.totalCalories, equals(0));
      expect(scan.effectiveHydrationMl, equals(600));
      expect(scan.healthScore, equals(10));
    });
  });

  group('BarcodeNutritionService.parseVolumeMl', () {
    test('parses liters and milliliters in English and Arabic accurately', () {
      expect(BarcodeNutritionService.parseVolumeMl('600 ml'), equals(600));
      expect(BarcodeNutritionService.parseVolumeMl('1.5 L'), equals(1500));
      expect(BarcodeNutritionService.parseVolumeMl('330ml'), equals(330));
      expect(BarcodeNutritionService.parseVolumeMl('1.5 لتر'), equals(1500));
      expect(BarcodeNutritionService.parseVolumeMl('250 مل'), equals(250));
      expect(BarcodeNutritionService.parseVolumeMl('100 g'), equals(0));
    });
  });

  group('FoodScanContextReconciler & V3 Serialization', () {
    test('recomputes live calories, macros, and hydration immediately (Bug #1 fix)', () {
      const baseContext = TraineeDietContext(
        traineeId: 't_42',
        targetCalories: 2200,
        targetProteinG: 160,
        targetCarbsG: 220,
        targetFatsG: 65,
        waterTargetLiters: 3.5,
        meals: [
          PlanMealSlot(
            slotId: 'v2_m1',
            labelAr: 'الفطار',
            calories: 400,
            proteinG: 30,
            carbsG: 45,
            fatsG: 10,
            isConsumed: true,
          ),
        ],
      );

      final chicken = VerifiedArabicFoodDb.entries
          .firstWhere((e) => e.id == 'chicken_grilled')
          .toVerifiedScanResult(customGrams: 200);

      final adoptedDuplicate = chicken.copyWith(
        id: 'scan_adopted',
        adoptedAsMealId: 'v2_m1',
      );

      final now = DateTime.now();
      final hydrationLogs = [
        HydrationLogEntry(
          id: 'h1',
          traineeId: 't_42',
          dateKey: formatLocalDateKey(now),
          waterMl: 600,
          rawVolumeMl: 600,
          loggedAt: now,
        ),
        HydrationLogEntry(
          id: 'h2',
          traineeId: 't_42',
          dateKey: formatLocalDateKey(now),
          waterMl: 255,
          rawVolumeMl: 300,
          drinkType: DrinkType.coffeeTea,
          loggedAt: now,
        ),
      ];

      final live = FoodScanContextReconciler.recomputeLiveContext(
        base: baseContext,
        history: [chicken, adoptedDuplicate],
        hydrationLogs: hydrationLogs,
      )!;

      // 400 (consumed slot) + 330 (200g grilled chicken); adoptedDuplicate NOT double-counted
      expect(live.consumedCaloriesToday, closeTo(730, 0.5));
      expect(live.consumedProteinToday, closeTo(92, 0.5));
      expect(live.consumedWaterMlToday, equals(855));
      expect(HydrationSyncService.sumEffectiveMl(hydrationLogs), equals(855));
    });

    test('round-trips V3 water, barcode, sourceType, and proteinDensityPct', () {
      final scan = FoodScanResult(
        id: 'v3_1',
        isFood: true,
        scanMode: ScanMode.water,
        sourceType: ScanSourceType.barcode,
        barcode: '6221000123456',
        imageHash: 'abc123def4567890',
        mealNameAr: 'شيكر بروتين بالحليب',
        mealNameEn: 'Protein Milk Shake',
        estimatedWeightGrams: 350,
        waterMl: 350,
        hydrationFactor: 0.9,
        drinkType: DrinkType.proteinShake,
        containerLabelAr: 'شيكر 350 مل',
        fillLevelPct: 100,
        totalCalories: 200,
        proteinG: 30,
        carbsG: 12,
        fatsG: 3.5,
        fiberG: 1,
        sugarG: 8,
        healthScore: 9,
        confidenceScore: 100,
        coachTipAr: 'ممتاز بعد التمرين.',
        items: const [],
        scannedAt: DateTime(2026, 12, 15, 10, 0),
      );

      expect(scan.effectiveHydrationMl, equals(315));
      expect(scan.proteinDensityPct, closeTo(60, 0.1));

      final row = scan.toSupabaseUpsert('t_42');
      final hydrated = FoodScanResult.fromSupabaseRow(row);
      expect(hydrated.scanMode, equals(ScanMode.water));
      expect(hydrated.sourceType, equals(ScanSourceType.barcode));
      expect(hydrated.barcode, equals('6221000123456'));
      expect(hydrated.waterMl, equals(350));
      expect(hydrated.hydrationFactor, equals(0.9));
      expect(hydrated.drinkType, equals(DrinkType.proteinShake));
      expect(hydrated.isSynced, isTrue);
    });
  });

  group('ImageQualityPrecheckService payload guard', () {
    test('enforces base64 ceiling strictly under Edge Function 4.2M cap', () {
      expect(ImageQualityPrecheckService.isBase64WithinBudget(0), isFalse);
      expect(ImageQualityPrecheckService.isBase64WithinBudget(250000), isTrue);
      expect(
        ImageQualityPrecheckService.isBase64WithinBudget(
          ImageQualityPrecheckService.maxUploadBase64Length,
        ),
        isTrue,
      );
      expect(
        ImageQualityPrecheckService.isBase64WithinBudget(4200001),
        isFalse,
      );
    });
  });

  group('FoodAiLearningService (Closed-Loop Self-Learning Flywheel)', () {
    test('normalizes Arabic hamza, taa-marbouta, alif-maqsura and blocks macro poisoning', () {
      expect(
        FoodAiLearningService.normalizeFoodKey('  أرز أبيض مطبوخ! '),
        equals('ارز ابيض مطبوخ'),
      );
      expect(
        FoodAiLearningService.normalizeFoodKey('كفتة مشوية على الفحم'),
        equals('كفته مشويه علي الفحم'),
      );

      // Valid cooked chicken breast per 100g
      expect(
        FoodAiLearningService.isValidPhysicsSample(
          grams: 180,
          kcalPer100g: 165,
          proteinPer100g: 31,
          carbsPer100g: 0,
          fatsPer100g: 3.6,
        ),
        isTrue,
      );

      // Impossible poisoned calories (> 920 kcal / 100g) or macro mass (> 105g / 100g)
      expect(
        FoodAiLearningService.isValidPhysicsSample(
          grams: 100,
          kcalPer100g: 1500,
          proteinPer100g: 20,
          carbsPer100g: 20,
          fatsPer100g: 10,
        ),
        isFalse,
      );
      expect(
        FoodAiLearningService.isValidPhysicsSample(
          grams: 100,
          kcalPer100g: 500,
          proteinPer100g: 60,
          carbsPer100g: 50,
          fatsPer100g: 10,
        ),
        isFalse,
      );
    });

    test('extracts personal plate memory into TraineeDietContext and builds delta payload', () {
      final aiRaw = FoodScanResult(
        id: 'scan_ai_1',
        isFood: true,
        scanMode: ScanMode.plate,
        sourceType: ScanSourceType.aiPlate,
        modelUsed: 'gemini-3.5-flash-lite',
        providerUsed: 'gemini',
        imageHash: '0123456789abcdef0123456789abcdef',
        mealNameAr: 'أرز ودجاج مشوي',
        mealNameEn: 'Rice & Grilled Chicken',
        estimatedWeightGrams: 400,
        totalCalories: 572,
        proteinG: 53.2,
        carbsG: 70,
        fatsG: 6.1,
        fiberG: 2,
        sugarG: 0,
        healthScore: 9,
        coachTipAr: 'وجبة ممتازة',
        items: const [
          ScannedFoodItem(
            nameAr: 'أرز أبيض مطبوخ',
            nameEn: 'Cooked Rice',
            estimatedGrams: 250,
            calories: 325,
            proteinG: 6.7,
            carbsG: 70,
            fatsG: 0.7,
          ),
          ScannedFoodItem(
            nameAr: 'صدر دجاج مشوي',
            nameEn: 'Grilled Chicken',
            estimatedGrams: 150,
            calories: 247,
            proteinG: 46.5,
            carbsG: 0,
            fatsG: 5.4,
          ),
        ],
        scannedAt: DateTime.now(),
      );

      // Trainee calibrates rice bowl down from 250g -> 180g
      final calibrated = FoodScanContextReconciler.updateItemGramsOnVisible(
        aiRaw,
        0,
        180,
      )!;
      expect(calibrated.isCalibratedByUser, isTrue);

      final ctx = FoodScanContextReconciler.recomputeLiveContext(
        base: const TraineeDietContext(traineeId: 't_99', role: 'trainer'),
        history: [calibrated],
        hydrationLogs: const [],
      )!;

      expect(ctx.personalPortionPriors, isNotEmpty);
      final edgeJson = ctx.toEdgeFunctionJson();
      expect(edgeJson['personal_portion_priors'], isA<List>());

      // Explicit opt-in consent gate: default false MUST return null.
      final denied = FoodAiLearningService.buildLearningPayload(
        originalAi: aiRaw,
        calibrated: calibrated,
        traineeId: 't_99',
        actorRole: 'trainer',
        eventType: 'coach_verified',
        localeOverride: 'ar',
      );
      expect(denied, isNull);

      final payload = FoodAiLearningService.buildLearningPayload(
        originalAi: aiRaw,
        calibrated: calibrated,
        traineeId: 't_99',
        actorRole: 'trainer',
        eventType: 'coach_verified',
        localeOverride: 'ar',
        consentForDataset: true,
      )!;

      expect(payload['consent_for_dataset'], isTrue);
      expect(payload['event_type'], equals('coach_verified'));
      expect(payload['model_used'], equals('gemini-3.5-flash-lite'));
      expect(payload['healed_response_json'], isA<Map>());
      final events = payload['events'] as List;
      final riceEvent = events.first as Map<String, dynamic>;
      expect(riceEvent['ai_grams'], equals(250.0));
      expect(riceEvent['corrected_grams'], equals(180.0));
      expect(riceEvent['kcal_per_100g'], closeTo(130.0, 1.0));
    });
  });

  group('Phase 1 Quota=10 & Coach AI Copilot Helpers', () {
    test('defaults daily AI quota limit and remaining to 10 photos per trainee', () {
      const defaults = AiScanQuotaInfo();
      expect(defaults.limit, equals(10));
      expect(defaults.remaining, equals(10));
      expect(defaults.isExhausted, isFalse);

      final parsed = AiScanQuotaInfo.fromJson({'used': 10});
      expect(parsed.limit, equals(10));
      expect(parsed.remaining, equals(0));
      expect(parsed.isExhausted, isTrue);
    });

    test('distinguishes coach/admin roles and builds human welcome without bot phrasing', () {
      expect(CoachAiCopilotService.isCoachOrAdminRole('Admin'), isTrue);
      expect(CoachAiCopilotService.isCoachOrAdminRole('trainer'), isTrue);
      expect(CoachAiCopilotService.isCoachOrAdminRole('Trainee'), isFalse);
      expect(CoachAiCopilotService.isCoachOrAdminRole(null), isFalse);

      final welcome = CoachAiCopilotService.buildFallbackWelcome(
        name: 'أحمد علي',
        goal: 'تنشيف',
      );
      expect(welcome, contains('أحمد'));
      expect(welcome, contains('تنشيف'));
      expect(welcome.toLowerCase(), isNot(contains('bot')));
      expect(welcome, isNot(contains('تفعيل حساب')));
      expect(welcome, isNot(contains('ذكاء')));
    });
  });
}
