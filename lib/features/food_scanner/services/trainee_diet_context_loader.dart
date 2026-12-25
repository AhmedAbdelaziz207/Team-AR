import 'dart:convert';
import 'dart:developer';

import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/diet/model/user_diet.dart';
import 'package:team_ar/features/diet/repos/meal_log_repository.dart';
import 'package:team_ar/features/diet/repos/user_diet_repository.dart';
import 'package:team_ar/features/diet_v2/models/diet_plan_model.dart';
import 'package:team_ar/features/diet_v2/repos/diet_repository_v2.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/repos/food_scanner_repository.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';

/// Aggregates active trainee profile, allergies, diet plan meals (V2 or V1),
/// unified daily hydration, and today's consumed totals.
class TraineeDietContextLoader {
  final DietRepositoryV2 _dietRepoV2;
  final UserDietRepository _userDietRepo;
  final MealLogRepository _mealLogRepo;
  final TraineesRepository _traineesRepo;
  final FoodScannerRepository _scannerRepo;
  final HydrationSyncService _hydrationService;

  TraineeDietContextLoader({
    required DietRepositoryV2 dietRepoV2,
    required UserDietRepository userDietRepo,
    required MealLogRepository mealLogRepo,
    required TraineesRepository traineesRepo,
    required FoodScannerRepository scannerRepo,
    required HydrationSyncService hydrationService,
  })  : _dietRepoV2 = dietRepoV2,
        _userDietRepo = userDietRepo,
        _mealLogRepo = mealLogRepo,
        _traineesRepo = traineesRepo,
        _scannerRepo = scannerRepo,
        _hydrationService = hydrationService;

  Future<String> _resolveTraineeId() async {
    final stored = await SharedPreferencesHelper.getString(AppConstants.userId);
    if (stored != null && stored.trim().isNotEmpty) return stored.trim();
    final token = await SharedPreferencesHelper.getString(AppConstants.token);
    if (token != null && token.trim().isNotEmpty) {
      return JwtHelper.extractUserId(token) ?? '';
    }
    return '';
  }

  /// Builds the latest [TraineeDietContext] with graceful offline fallbacks.
  Future<TraineeDietContext> loadActiveContext() async {
    final traineeId = await _resolveTraineeId();
    final role = (await SharedPreferencesHelper.getString(AppConstants.userRole))
            ?.toLowerCase()
            .trim() ??
        '';
    final isAdminOrTrainer = role == 'admin' ||
        role == 'adimn' ||
        role == 'administrator' ||
        role == 'trainer';

    if (isAdminOrTrainer) {
      final waterMl = traineeId.isEmpty
          ? 0.0
          : await _hydrationService.getTodayTotalMl(
              traineeId,
              syncFromCloud: false,
            );
      return TraineeDietContext(
        traineeId: traineeId,
        role: role,
        goal: safeTr(
          'foodScanner.defaultGoalContext',
          fallback: 'تقييم غذائي رياضي احترافي',
        ),
        waterTargetLiters: 3.5,
        consumedWaterMlToday: waterMl,
      );
    }

    if (traineeId.isEmpty) {
      return const TraineeDietContext(traineeId: '');
    }

    final profile = await _loadTraineeProfile(traineeId);
    final v2Plan = await _loadV2Plan(traineeId);

    List<PlanMealSlot> slots = const [];
    double targetCal = 0;
    double targetP = 0;
    double targetC = 0;
    double targetF = 0;
    double waterTargetL = _smartWaterTarget(profile?.weight?.toDouble());

    if (v2Plan != null &&
        (v2Plan.meals.isNotEmpty || v2Plan.targetCalories > 0)) {
      slots = v2Plan.meals.map((m) {
        return PlanMealSlot(
          slotId: 'v2_${m.id}',
          v2MealId: m.id,
          labelAr: _translateV2MealType(m.mealType),
          calories: m.totalCalories,
          proteinG: m.totalProtein,
          carbsG: m.totalCarbs,
          fatsG: m.totalFats,
          isConsumed: m.isConsumed,
          ingredientNames: m.ingredients
              .map((i) => i.name.trim())
              .where((s) => s.isNotEmpty)
              .toList(),
        );
      }).toList();
      targetCal = v2Plan.targetCalories;
      targetP = v2Plan.targetProtein;
      targetC = v2Plan.targetCarbs;
      targetF = v2Plan.targetFats;
      if (v2Plan.waterTargetLiters > 0) {
        waterTargetL = v2Plan.waterTargetLiters;
      }
    } else {
      slots = await _loadLegacySlots(traineeId);
      for (final slot in slots) {
        targetCal += slot.calories;
        targetP += slot.proteinG;
        targetC += slot.carbsG;
        targetF += slot.fatsG;
      }
    }

    double consumedCal = 0;
    double consumedP = 0;
    double consumedC = 0;
    double consumedF = 0;

    for (final slot in slots) {
      if (slot.isConsumed) {
        consumedCal += slot.calories;
        consumedP += slot.proteinG;
        consumedC += slot.carbsG;
        consumedF += slot.fatsG;
      }
    }

    final scans = await _scannerRepo.getHistory(
      traineeId: traineeId,
      syncFromCloud: false,
    );
    final now = DateTime.now();
    for (final scan in scans) {
      final d = scan.scannedAt.toLocal();
      final isToday =
          d.year == now.year && d.month == now.month && d.day == now.day;
      final alreadyCountedInSlot = scan.adoptedAsMealId != null;
      if (isToday && !alreadyCountedInSlot) {
        consumedCal += scan.totalCalories;
        consumedP += scan.proteinG;
        consumedC += scan.carbsG;
        consumedF += scan.fatsG;
      }
    }

    final consumedWaterMl = await _hydrationService.getTodayTotalMl(
      traineeId,
      syncFromCloud: false,
    );

    return TraineeDietContext(
      traineeId: traineeId,
      role: role,
      goal: profile?.aimOfJoin,
      weightKg: profile?.weight?.toDouble(),
      heightCm: profile?.long,
      age: profile?.age,
      gender: profile?.gender,
      allergies: profile?.allergyOfFood,
      foodSystem: profile?.foodSystem,
      targetCalories: targetCal,
      targetProteinG: targetP,
      targetCarbsG: targetC,
      targetFatsG: targetF,
      waterTargetLiters: waterTargetL,
      consumedCaloriesToday: consumedCal,
      consumedProteinToday: consumedP,
      consumedCarbsToday: consumedC,
      consumedFatsToday: consumedF,
      consumedWaterMlToday: consumedWaterMl,
      meals: slots,
    );
  }

  static double _smartWaterTarget(double? weightKg) {
    if (weightKg == null || weightKg <= 30) return 3.0;
    // Athletic baseline: ~38 ml per kg body weight rounded to nearest 0.5L
    final raw = (weightKg * 0.038).clamp(2.5, 4.5);
    return (raw * 2).round() / 2.0;
  }

  Future<TraineeModel?> _loadTraineeProfile(String traineeId) async {
    try {
      final cached = await _traineesRepo.getCachedLoggedUser(traineeId);
      if (cached != null) return cached;
      final remote = await _traineesRepo.getLoggedUser(traineeId);
      return remote.whenOrNull(success: (t) => t);
    } catch (e) {
      log('TraineeDietContextLoader profile fallback: $e');
      return null;
    }
  }

  Future<DietPlanModel?> _loadV2Plan(String traineeId) async {
    try {
      return await _dietRepoV2.getDietPlanForTrainee(traineeId);
    } catch (e) {
      log('TraineeDietContextLoader V2 plan fallback: $e');
      return null;
    }
  }

  Future<List<PlanMealSlot>> _loadLegacySlots(String traineeId) async {
    List<UserDiet> entries = const [];

    try {
      String? raw = await SharedPreferencesHelper.getString(
        '${AppConstants.userDiet}_$traineeId',
      );
      if (raw == null || raw.isEmpty) {
        raw = await SharedPreferencesHelper.getString(AppConstants.userDiet);
      }
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        entries = decoded
            .whereType<Map>()
            .map((e) => UserDiet.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (e) {
      log('TraineeDietContextLoader local legacy diet error: $e');
    }

    if (entries.isEmpty) {
      try {
        final res = await _userDietRepo.getUserDiet(id: traineeId);
        entries = res?.whenOrNull(success: (list) => list) ?? const [];
      } catch (e) {
        log('TraineeDietContextLoader remote legacy diet error: $e');
      }
    }

    if (entries.isEmpty) return const [];

    Map<int, bool> todayLogs = const {};
    try {
      todayLogs = await _mealLogRepo.getTodayMealLogs(traineeId);
    } catch (e) {
      log('TraineeDietContextLoader todayLogs fallback: $e');
    }

    final grouped = <int, List<UserDiet>>{};
    for (final entry in entries) {
      final type = entry.foodType;
      if (type == null) continue;
      grouped.putIfAbsent(type, () => []).add(entry);
    }

    final sortedKeys = grouped.keys.toList()..sort();
    return sortedKeys.map((foodType) {
      final list = grouped[foodType]!;
      double cal = 0, p = 0, c = 0, f = 0;
      final ingredients = <String>[];

      for (final d in list) {
        cal += d.meal?.numOfCalories ?? d.totalCalories?.toDouble() ?? 0;
        p += d.meal?.numOfProtein ?? 0;
        c += d.meal?.numOfCarbs ?? 0;
        f += d.meal?.numOfFats ?? 0;
        final arName = d.meal?.arabicName?.trim();
        final enName = d.meal?.name?.trim();
        final resolvedName =
            (arName != null && arName.isNotEmpty) ? arName : (enName ?? '');
        if (resolvedName.isNotEmpty) ingredients.add(resolvedName);
      }

      return PlanMealSlot(
        slotId: 'legacy_$foodType',
        legacyFoodType: foodType,
        labelAr: _legacyMealLabel(foodType),
        calories: cal,
        proteinG: p,
        carbsG: c,
        fatsG: f,
        isConsumed: todayLogs[foodType] == true,
        ingredientNames: ingredients,
      );
    }).toList();
  }

  static String _translateV2MealType(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'breakfast':
        return safeTr('foodScanner.slotBreakfast', fallback: 'الفطار');
      case 'lunch':
        return safeTr('foodScanner.slotLunch', fallback: 'الغداء');
      case 'dinner':
        return safeTr('foodScanner.slotDinner', fallback: 'العشاء');
      case 'snack':
      case 'snacks':
        return safeTr('foodScanner.slotSnack', fallback: 'سناك');
      case 'pre_workout':
        return safeTr('foodScanner.slotPreWorkout', fallback: 'قبل التمرين');
      case 'post_workout':
        return safeTr('foodScanner.slotPostWorkout', fallback: 'بعد التمرين');
      default:
        return raw.trim().isEmpty
            ? safeTr('foodScanner.slotPlanMeal', fallback: 'وجبة الخطة')
            : raw.trim();
    }
  }

  static String _legacyMealLabel(int foodType) => switch (foodType) {
        1 => safeTr('First Meal', fallback: 'الوجبة الأولى'),
        2 => safeTr('Second Meal', fallback: 'الوجبة الثانية'),
        3 => safeTr('Third Meal', fallback: 'الوجبة الثالثة'),
        4 => safeTr('Fourth Meal', fallback: 'الوجبة الرابعة'),
        5 => safeTr('Fifth Meal', fallback: 'الوجبة الخامسة'),
        6 => safeTr('Sixth Meal', fallback: 'الوجبة السادسة'),
        _ => safeTr('foodScanner.slotPlanMeal', fallback: 'وجبة الخطة'),
      };
}
