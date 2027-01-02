import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/food_scanner/logic/food_scanner_cubit.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/repos/food_scanner_repository.dart';
import 'package:team_ar/features/food_scanner/services/diet_plan_matcher_service.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import 'package:team_ar/features/food_scanner/services/trainee_diet_context_loader.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';
import 'package:team_ar/features/food_scanner/ui/food_scanner_screen.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/nutrition_result_section.dart';

class _FakeRepo extends Fake implements FoodScannerRepository {
  final List<FoodScanResult> saved = [];
  int feedbackCalls = 0;

  @override
  Future<List<FoodScanResult>> getHistory({
    String? traineeId,
    bool syncFromCloud = true,
  }) async =>
      List.unmodifiable(saved);

  @override
  Future<List<FoodScanResult>> saveToHistory(
    FoodScanResult item, {
    String? traineeId,
  }) async {
    saved.removeWhere((e) => e.id == item.id);
    saved.insert(0, item);
    return List.unmodifiable(saved);
  }

  @override
  Future<List<FoodScanResult>> deleteHistoryItem(
    String id, {
    String? traineeId,
  }) async {
    saved.removeWhere((e) => e.id == id);
    return List.unmodifiable(saved);
  }

  @override
  Future<AiScanQuotaInfo?> fetchDailyQuota({
    required String traineeId,
    String? role,
  }) async =>
      const AiScanQuotaInfo(used: 1, limit: 10, remaining: 9);

  @override
  Future<bool> submitLearningFeedback({
    required FoodScanResult originalAi,
    required FoodScanResult calibrated,
    required String traineeId,
    String? actorRole,
    required String eventType,
    PlateSizeHint plateSizeHint = PlateSizeHint.medium,
    bool consentForDataset = false,
  }) async {
    feedbackCalls++;
    return consentForDataset;
  }

  @override
  Future<FoodAnalyzeResponse> analyzeFoodPhotoWithQuota(
    File imageFile, {
    ScanMode scanMode = ScanMode.plate,
    PlateSizeHint plateSizeHint = PlateSizeHint.medium,
    ContainerSizeHint containerSizeHint = ContainerSizeHint.mediumPlate,
    String? userNote,
    TraineeDietContext? traineeContext,
    bool autoSave = true,
  }) async =>
      FoodAnalyzeResponse(result: _sampleMeal());

  @override
  DailyScannedNutritionSummary computeTodayTotals(
    List<FoodScanResult> history, {
    double todayWaterMl = 0,
  }) =>
      DailyScannedNutritionSummary(
        calories: history.fold(0, (s, e) => s + e.totalCalories),
        mealsCount: history.length,
        waterMl: todayWaterMl,
      );
}

class _FakeContextLoader extends Fake implements TraineeDietContextLoader {
  @override
  Future<TraineeDietContext> loadActiveContext() async =>
      const TraineeDietContext(
        traineeId: 'u_test_1',
        targetCalories: 2100,
        targetProteinG: 160,
        allergies: 'فول سوداني',
      );
}

class _FakeHydrationService extends Fake implements HydrationSyncService {
  @override
  Future<List<HydrationLogEntry>> getTodayEntries(
    String traineeId, {
    bool syncFromCloud = true,
  }) async =>
      const [];
}

FoodScanResult _sampleMeal() => FoodScanResult(
      id: 'ux_meal_1',
      isFood: true,
      mealNameAr: 'كشري مصري كامل مع بصل مقلي وصلصة طماطم',
      mealNameEn: 'Egyptian Koshari',
      estimatedWeightGrams: 450,
      totalCalories: 670,
      proteinG: 22,
      carbsG: 115,
      fatsG: 14,
      fiberG: 11.5,
      saturatedFatG: 2.2,
      sugarG: 8,
      sodiumMg: 620,
      healthScore: 7,
      confidenceScore: 80,
      allergyWarnings: const ['تحذير حساسية: قد تحتوي الوجبة على (فول سوداني)'],
      coachTipAr: 'قلّل البصل المقلي لخفض الدهون.',
      items: const [
        ScannedFoodItem(
          nameAr: 'كشري مشكل مطبوخ',
          nameEn: 'Cooked Koshari',
          estimatedGrams: 350,
          calories: 620,
          proteinG: 20,
          carbsG: 107,
          fatsG: 13,
          fiberG: 9.5,
          saturatedFatG: 2.0,
          sugarG: 6,
          sodiumMg: 540,
          confidencePct: 68,
          confidenceReasonAr: 'وعاء عميق يخفي الكمية',
        ),
        ScannedFoodItem(
          nameAr: 'سلطة خضراء طازجة',
          nameEn: 'Fresh Green Salad',
          estimatedGrams: 100,
          calories: 50,
          proteinG: 2,
          carbsG: 8,
          fatsG: 1,
          fiberG: 2.0,
          saturatedFatG: 0.2,
          sugarG: 2,
          sodiumMg: 80,
          confidencePct: 90,
          confidenceReasonAr: 'واضح بصرياً',
        ),
      ],
      scannedAt: DateTime(2026, 12, 28, 12, 30),
    ).withRecomputedTotals();

Widget _wrapRtlSmallLargeFont(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    minTextAdapt: true,
    builder: (_, __) => MediaQuery(
      data: const MediaQueryData(
        size: Size(320, 568),
        textScaler: TextScaler.linear(1.5),
      ),
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('NutritionResultSection: no overflow on 320x568 @ 1.5x, single allergy, details collapsed, unified units', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final meal = _sampleMeal();
    final eval = DietPlanMatcherService.evaluate(
      scan: meal,
      context: const TraineeDietContext(
        traineeId: 'u_test_1',
        allergies: 'فول سوداني',
        targetCalories: 2100,
      ),
    );

    await tester.pumpWidget(
      _wrapRtlSmallLargeFont(
        Scaffold(
          backgroundColor: FoodScannerTokens.canvas,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: NutritionResultSection(
              result: meal,
              portionMultiplier: 1.0,
              planEvaluation: eval,
              dietContext: const TraineeDietContext(
                traineeId: 'u_test_1',
                targetCalories: 2100,
              ),
              isAdoptingSwap: false,
              consentForDataset: false,
              onConsentChanged: (_) {},
              onContainerSizeChanged: (_) {},
              onPortionChanged: (_) {},
              onToggleQuickAdjustment: (_) {},
              onEditIngredientGrams: (_, __) {},
              onRemoveIngredient: (_) {},
              onAddMissingIngredient: () {},
              onAdoptMeal: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Single allergy banner only.
    expect(find.text('تنبيه حساسية فوري من ملفك الصحي'), findsOneWidget);
    // Editing reachable without scrolling / tab switching.
    expect(find.text('حجم الوعاء؟ (لضبط الوزن بدقة)'), findsOneWidget);
    expect(find.text('كشري مشكل مطبوخ'), findsOneWidget);
    // Unified units on Hero card.
    expect(find.textContaining('ألياف 11.5 جم'), findsOneWidget);
    expect(find.textContaining('مشبعة 2.2 جم'), findsOneWidget);
    // Details collapsed by default.
    expect(find.text('صوديوم'), findsNothing);

    // Expand details and verify zero overflow + identical unified units!
    await tester.ensureVisible(find.text('التفاصيل ومطابقة الخطة'));
    await tester.tap(find.text('التفاصيل ومطابقة الخطة'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('11.5 جم'), findsOneWidget);
    expect(find.text('2.2 جم'), findsOneWidget);
    expect(find.text('620 ملجم'), findsOneWidget);
    // Optional opt-in dataset consent toggle defaults OFF inside collapsed Details.
    final consentSwitch = find.byType(SwitchListTile);
    expect(consentSwitch, findsOneWidget);
    expect(tester.widget<SwitchListTile>(consentSwitch).value, isFalse);
  });

  testWidgets('FoodScannerScreen: no daily total/water card, sticky Add with Undo, zero overflow on 320x568 @ 1.5x', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _FakeRepo();
    final cubit = FoodScannerCubit(
      repo,
      _FakeContextLoader(),
      _FakeHydrationService(),
      usualPortionStore: UsualPortionStore(),
    );
    addTearDown(cubit.close);

    await tester.pumpWidget(
      _wrapRtlSmallLargeFont(
        BlocProvider.value(
          value: cubit,
          child: const FoodScannerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Daily total & water card moved to Diary.
    expect(find.textContaining('متبقي اليوم:'), findsNothing);
    expect(find.text('اليوميات'), findsOneWidget);

    // Simulate draft scan ready (after taking photo: Tap 1 Capture -> Shutter -> Tap 2 Add = 2 in-app taps!)
    cubit.emit(cubit.state.toSuccess(
      baseResult: _sampleMeal(),
      planEvaluation: null,
      mode: ScanMode.plate,
      isSaved: false,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Sticky Add CTA is visible & tapping saves once with Undo snackbar.
    final addBtn = find.textContaining('إضافة لليوميات');
    expect(addBtn, findsOneWidget);
    await tester.tap(addBtn);
    await tester.pumpAndSettle();

    expect(repo.saved.length, equals(1));
    // Dataset feedback MUST NOT be submitted when opt-in consent is OFF.
    expect(repo.feedbackCalls, equals(0));
    expect(find.text('تراجع'), findsOneWidget);
    expect(find.text('تمت الإضافة لليوميات ✓'), findsOneWidget);

    // Undo reverts cleanly without deleting draft edits.
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
    expect(find.textContaining('إضافة لليوميات'), findsOneWidget);
  });
}
