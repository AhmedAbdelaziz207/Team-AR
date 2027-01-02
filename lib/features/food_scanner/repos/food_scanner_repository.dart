import 'dart:developer';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/features/diet/repos/meal_log_repository.dart';
import 'package:team_ar/features/diet_v2/repos/diet_repository_v2.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/barcode_nutrition_service.dart';
import 'package:team_ar/features/food_scanner/services/food_ai_learning_service.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_local_store.dart';
import 'package:team_ar/features/food_scanner/services/food_scanner_edge_client.dart';

export 'package:team_ar/features/food_scanner/services/food_scanner_edge_client.dart'
    show FoodAnalyzeResponse, FoodScannerException;

class FoodScannerRepository {
  final DietRepositoryV2? _dietRepoV2;
  final MealLogRepository? _mealLogRepo;
  final SupabaseClient? _supabaseOverride;
  final FoodScanLocalStore _localStore = FoodScanLocalStore();
  late final BarcodeNutritionService _barcodeService =
      BarcodeNutritionService(client: _supabaseOverride);
  late final FoodScannerEdgeClient _edgeClient =
      FoodScannerEdgeClient(() => _client);
  late final FoodAiLearningService _learningService =
      FoodAiLearningService(() => _client);

  FoodScannerRepository({
    DietRepositoryV2? dietRepoV2,
    MealLogRepository? mealLogRepo,
    SupabaseClient? client,
  })  : _dietRepoV2 = dietRepoV2,
        _mealLogRepo = mealLogRepo,
        _supabaseOverride = client;

  SupabaseClient get _client => _supabaseOverride ?? Supabase.instance.client;

  Future<FoodScanResult?> lookupBarcode(String barcode) =>
      _barcodeService.lookupBarcode(barcode);

  Future<AiScanQuotaInfo?> fetchDailyQuota({
    required String traineeId,
    String? role,
  }) =>
      _edgeClient.fetchDailyQuota(traineeId: traineeId, role: role);

  Future<bool> submitLearningFeedback({
    required FoodScanResult originalAi,
    required FoodScanResult calibrated,
    required String traineeId,
    String? actorRole,
    required String eventType,
    PlateSizeHint plateSizeHint = PlateSizeHint.medium,
    bool consentForDataset = false,
  }) =>
      _learningService.submitFeedback(
        originalAi: originalAi,
        calibrated: calibrated,
        traineeId: traineeId,
        actorRole: actorRole,
        eventType: eventType,
        plateSizeHint: plateSizeHint,
        consentForDataset: consentForDataset,
      );

  Future<FoodAnalyzeResponse> analyzeFoodPhotoWithQuota(
    File imageFile, {
    ScanMode scanMode = ScanMode.plate,
    PlateSizeHint plateSizeHint = PlateSizeHint.medium,
    ContainerSizeHint containerSizeHint = ContainerSizeHint.mediumPlate,
    String? userNote,
    TraineeDietContext? traineeContext,
    bool autoSave = true,
  }) async {
    final response = await _edgeClient.analyzeImage(
      imageFile,
      scanMode: scanMode,
      plateSizeHint: plateSizeHint,
      containerSizeHint: containerSizeHint,
      userNote: userNote,
      traineeContext: traineeContext,
    );
    if (autoSave) {
      await saveToHistory(
        response.result,
        traineeId: traineeContext?.traineeId,
      );
    }
    return response;
  }

  Future<FoodScanResult> analyzeFoodPhoto(
    File imageFile, {
    ScanMode scanMode = ScanMode.plate,
    String? userNote,
    TraineeDietContext? traineeContext,
    bool autoSave = true,
  }) async {
    final res = await analyzeFoodPhotoWithQuota(
      imageFile,
      scanMode: scanMode,
      userNote: userNote,
      traineeContext: traineeContext,
      autoSave: autoSave,
    );
    return res.result;
  }

  Future<List<FoodScanResult>> getHistory({
    String? traineeId,
    bool syncFromCloud = true,
  }) async {
    final uid = await _localStore.resolveUserId(traineeId);
    if (uid.isEmpty || uid == 'guest' || uid == 'admin') return const [];

    final key = '${FoodScanLocalStore.historyPrefPrefix}$uid';
    final local = await _localStore.readList(key);
    if (!syncFromCloud) return local;

    try {
      final res = await _client
          .from('trainee_food_scans')
          .select()
          .eq('trainee_id', uid)
          .order('scanned_at', ascending: false)
          .limit(FoodScanLocalStore.maxHistoryItems);

      final cloud = (res as List)
          .whereType<Map>()
          .where((row) => row['trainee_id']?.toString().trim() == uid)
          .map(
            (row) => FoodScanResult.fromSupabaseRow(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();

      final merged = _localStore.mergeLocalAndCloud(local: local, cloud: cloud);
      await _localStore.writeList(key, merged);
      return merged;
    } catch (e) {
      log('FoodScannerRepository.getHistory cloud fallback: $e');
      return local;
    }
  }

  Future<List<FoodScanResult>> getScansForTrainee(
    String traineeId, {
    int limit = 15,
  }) async {
    final cleanId = traineeId.trim();
    if (cleanId.isEmpty || cleanId == 'guest' || cleanId == 'admin') {
      return const [];
    }

    final coachCacheKey = _localStore.coachCacheKey(cleanId);
    final cachedCoach = await _localStore.readList(coachCacheKey);

    try {
      final res = await _client
          .from('trainee_food_scans')
          .select()
          .eq('trainee_id', cleanId)
          .order('scanned_at', ascending: false)
          .limit(limit);

      final cloud = (res as List)
          .whereType<Map>()
          .where((row) => row['trainee_id']?.toString().trim() == cleanId)
          .map(
            (row) => FoodScanResult.fromSupabaseRow(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList();

      await _localStore.writeList(coachCacheKey, cloud);
      if (cloud.isNotEmpty) return cloud;
    } catch (e) {
      log('FoodScannerRepository.getScansForTrainee fallback ($cleanId): $e');
    }

    if (cachedCoach.isNotEmpty) return cachedCoach;
    final activeUid = await _localStore.resolveUserId();
    if (activeUid == cleanId) {
      return _localStore.readList('${FoodScanLocalStore.historyPrefPrefix}$cleanId');
    }
    return const [];
  }

  Future<List<FoodScanResult>> saveToHistory(
    FoodScanResult item, {
    String? traineeId,
  }) async {
    final uid = await _localStore.resolveUserId(traineeId);
    if (uid.isEmpty || uid == 'guest' || uid == 'admin') {
      return [item];
    }
    final key = '${FoodScanLocalStore.historyPrefPrefix}$uid';
    final current = List<FoodScanResult>.from(await _localStore.readList(key));
    current.removeWhere((e) => e.id == item.id);
    current.insert(0, item);
    final trimmed = current.length > FoodScanLocalStore.maxHistoryItems
        ? current.sublist(0, FoodScanLocalStore.maxHistoryItems)
        : current;

    await _localStore.writeList(key, trimmed);

    try {
      await _client
          .from('trainee_food_scans')
          .upsert(item.toSupabaseUpsert(uid), onConflict: 'id');

      final syncedItem = item.copyWith(isSynced: true);
      final updatedList =
          trimmed.map((e) => e.id == syncedItem.id ? syncedItem : e).toList();
      await _localStore.writeList(key, updatedList);
      return updatedList;
    } catch (e) {
      log('FoodScannerRepository.saveToHistory cloud warning: $e');
    }
    return trimmed;
  }

  Future<List<FoodScanResult>> deleteHistoryItem(
    String id, {
    String? traineeId,
  }) async {
    final uid = await _localStore.resolveUserId(traineeId);
    if (uid.isEmpty || uid == 'guest' || uid == 'admin') return const [];
    final key = '${FoodScanLocalStore.historyPrefPrefix}$uid';
    final current = List<FoodScanResult>.from(await _localStore.readList(key));
    current.removeWhere((e) => e.id == id);
    await _localStore.writeList(key, current);

    try {
      await _client
          .from('trainee_food_scans')
          .delete()
          .eq('id', id)
          .eq('trainee_id', uid);
    } catch (e) {
      log('FoodScannerRepository.deleteHistoryItem cloud warning: $e');
    }
    return current;
  }

  Future<FoodScanResult> adoptScanAsPlanMeal({
    required FoodScanResult scan,
    required PlanMealSlot slot,
    required String traineeId,
  }) async {
    if (traineeId.trim().isNotEmpty) {
      try {
        if (slot.v2MealId != null && _dietRepoV2 != null) {
          await _dietRepoV2.toggleMealConsumed(
            mealId: slot.v2MealId!,
            traineeId: traineeId,
            isConsumed: true,
          );
        } else if (slot.legacyFoodType != null && _mealLogRepo != null) {
          await _mealLogRepo.toggleMealDone(
            userId: traineeId,
            mealId: slot.legacyFoodType!,
            completed: true,
          );
        }
      } catch (e) {
        log('FoodScannerRepository.adoptScanAsPlanMeal toggle warning: $e');
      }
    }

    final resolvedStatus = scan.planMatchStatus == PlanMatchStatus.inPlan
        ? PlanMatchStatus.inPlan
        : PlanMatchStatus.smartSwap;

    final updated = scan.copyWith(
      adoptedAsMealId: slot.slotId,
      adoptedAsMealLabel: slot.labelAr,
      matchedMealLabel: slot.labelAr,
      planMatchStatus: resolvedStatus,
      isSynced: false,
    );

    final history = await saveToHistory(updated, traineeId: traineeId);
    return history.firstWhere((e) => e.id == updated.id, orElse: () => updated);
  }

  DailyScannedNutritionSummary computeTodayTotals(
    List<FoodScanResult> history, {
    double todayWaterMl = 0,
  }) {
    final now = DateTime.now();
    double calories = 0, protein = 0, carbs = 0, fats = 0, fiber = 0, sugar = 0;
    int count = 0, inPlanCount = 0, swapCount = 0, outOfPlanCount = 0;

    for (final item in history) {
      final d = item.scannedAt.toLocal();
      if (d.year == now.year && d.month == now.month && d.day == now.day) {
        calories += item.totalCalories;
        protein += item.proteinG;
        carbs += item.carbsG;
        fats += item.fatsG;
        fiber += item.fiberG;
        sugar += item.sugarG;
        count++;
        if (item.planMatchStatus == PlanMatchStatus.inPlan) {
          inPlanCount++;
        } else if (item.planMatchStatus == PlanMatchStatus.smartSwap ||
            item.adoptedAsMealId != null) {
          swapCount++;
        } else if (item.planMatchStatus == PlanMatchStatus.outOfPlan) {
          outOfPlanCount++;
        }
      }
    }

    return DailyScannedNutritionSummary(
      calories: calories,
      proteinG: protein,
      carbsG: carbs,
      fatsG: fats,
      fiberG: fiber,
      sugarG: sugar,
      waterMl: todayWaterMl,
      mealsCount: count,
      inPlanCount: inPlanCount,
      swapCount: swapCount,
      outOfPlanCount: outOfPlanCount,
    );
  }
}
