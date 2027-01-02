import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/repos/food_scanner_repository.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_context_reconciler.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';

/// Pure persistence coordinator for saving scans, logging hydration,
/// submitting learning feedback, and updating usual portions without bloating the Cubit.
class FoodScannerPersistenceHelper {
  final FoodScannerRepository repo;
  final HydrationSyncService hydrationService;
  final UsualPortionStore usualPortionStore;

  const FoodScannerPersistenceHelper({
    required this.repo,
    required this.hydrationService,
    required this.usualPortionStore,
  });

  Future<({
    FoodScanResult saved,
    List<FoodScanResult> history,
    List<HydrationLogEntry> hydrationLogs,
    Map<String, UsualPortionEntry> usualPortions,
    TraineeDietContext? liveContext,
    DailyScannedNutritionSummary totals,
    PlanMatchEvaluation? evaluation,
  })> commitMeal({
    required FoodScanResult displayResult,
    required FoodScanResult baseResult,
    required FoodScanResult? originalAi,
    required TraineeDietContext? dietContext,
    required List<HydrationLogEntry> currentHydrationLogs,
    required Map<String, UsualPortionEntry> currentUsualPortions,
    required PlateSizeHint plateSizeHint,
    required bool wasAlreadySaved,
    bool consentForDataset = false,
  }) async {
    final traineeId = dietContext?.traineeId ?? '';
    final eval = FoodScanContextReconciler.evaluateIfAvailable(
      displayResult,
      dietContext,
    );
    final toSave = displayResult.copyWith(
      planMatchStatus: eval?.status ?? displayResult.planMatchStatus,
      matchedMealLabel:
          eval?.bestMealSlot?.labelAr ?? displayResult.matchedMealLabel,
      isSynced: false,
    );

    if (consentForDataset && !toSave.sourceType.isZeroAi) {
      final isCoach = dietContext?.isCoachOrAdmin ?? false;
      repo.submitLearningFeedback(
        originalAi: originalAi ?? baseResult,
        calibrated: toSave,
        traineeId: traineeId,
        actorRole: dietContext?.role,
        eventType: isCoach
            ? 'coach_verified'
            : (toSave.isCalibratedByUser ? 'meal_calibrate' : 'accurate_confirm'),
        plateSizeHint: plateSizeHint,
        consentForDataset: true,
      );
    }

    final updatedHistory = await repo.saveToHistory(toSave, traineeId: traineeId);
    List<HydrationLogEntry> hydrationLogs = currentHydrationLogs;
    if (!wasAlreadySaved && toSave.effectiveHydrationMl > 0) {
      final hydRes = await hydrationService.logWater(
        traineeId: traineeId,
        rawVolumeMl: toSave.waterMl,
        drinkType: toSave.drinkType ?? DrinkType.pureWater,
        hydrationFactor: toSave.hydrationFactor,
        labelAr: toSave.mealNameAr,
        sourceType: toSave.sourceType.apiValue,
        calories: toSave.totalCalories,
        sugarG: toSave.sugarG,
      );
      hydrationLogs = hydRes.entries;
    }

    final recorded = await usualPortionStore.recordPortions(
      userId: traineeId,
      items: [
        for (final item in toSave.items)
          if (item.isUserAdjusted ||
              toSave.isCalibratedByUser ||
              toSave.sourceType.isZeroAi)
            (nameAr: item.nameAr, grams: item.estimatedGrams),
      ],
    );

    final liveContext = FoodScanContextReconciler.recomputeLiveContext(
      base: dietContext,
      history: updatedHistory,
      hydrationLogs: hydrationLogs,
    );
    final totalWaterMl = HydrationSyncService.sumEffectiveMl(hydrationLogs);
    return (
      saved: toSave,
      history: updatedHistory,
      hydrationLogs: hydrationLogs,
      usualPortions: recorded.isNotEmpty ? recorded : currentUsualPortions,
      liveContext: liveContext,
      totals: repo.computeTodayTotals(updatedHistory, todayWaterMl: totalWaterMl),
      evaluation: eval,
    );
  }
}
