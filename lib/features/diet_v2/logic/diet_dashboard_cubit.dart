import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/repos/food_scanner_repository.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import '../models/diet_plan_model.dart';
import '../repos/diet_repository_v2.dart';

class DietDashboardState {
  final DietPlanModel? dietPlan;
  final List<FoodScanResult> todayScannedMeals;
  final double waterConsumedLiters;
  final bool isLoading;
  final String? errorMessage;
  final bool isFromCache;

  const DietDashboardState({
    this.dietPlan,
    this.todayScannedMeals = const [],
    this.waterConsumedLiters = 0.0,
    this.isLoading = false,
    this.errorMessage,
    this.isFromCache = false,
  });

  /// Non-adopted scanned meals only (avoids double-counting plan meals).
  List<FoodScanResult> get extraScannedMeals => todayScannedMeals
      .where((m) => m.adoptedAsMealId == null && !m.isPureWater)
      .toList();

  double get consumedCalories {
    final planSum = dietPlan == null
        ? 0.0
        : dietPlan!.meals
            .where((m) => m.isConsumed)
            .fold(0.0, (sum, m) => sum + m.totalCalories);
    final scanSum =
        extraScannedMeals.fold(0.0, (sum, m) => sum + m.totalCalories);
    return planSum + scanSum;
  }

  double get consumedProtein {
    final planSum = dietPlan == null
        ? 0.0
        : dietPlan!.meals
            .where((m) => m.isConsumed)
            .fold(0.0, (sum, m) => sum + m.totalProtein);
    final scanSum = extraScannedMeals.fold(0.0, (sum, m) => sum + m.proteinG);
    return planSum + scanSum;
  }

  double get consumedCarbs {
    final planSum = dietPlan == null
        ? 0.0
        : dietPlan!.meals
            .where((m) => m.isConsumed)
            .fold(0.0, (sum, m) => sum + m.totalCarbs);
    final scanSum = extraScannedMeals.fold(0.0, (sum, m) => sum + m.carbsG);
    return planSum + scanSum;
  }

  double get consumedFats {
    final planSum = dietPlan == null
        ? 0.0
        : dietPlan!.meals
            .where((m) => m.isConsumed)
            .fold(0.0, (sum, m) => sum + m.totalFats);
    final scanSum = extraScannedMeals.fold(0.0, (sum, m) => sum + m.fatsG);
    return planSum + scanSum;
  }

  double get remainingCalories {
    if (dietPlan == null) return 0.0;
    final rem = dietPlan!.targetCalories - consumedCalories;
    return rem > 0 ? rem : 0.0;
  }

  double get caloriesProgress {
    if (dietPlan == null || dietPlan!.targetCalories <= 0) return 0.0;
    return (consumedCalories / dietPlan!.targetCalories).clamp(0.0, 1.0);
  }

  double get waterProgress {
    if (dietPlan == null || dietPlan!.waterTargetLiters <= 0) return 0.0;
    return (waterConsumedLiters / dietPlan!.waterTargetLiters).clamp(0.0, 1.0);
  }

  DietDashboardState copyWith({
    DietPlanModel? dietPlan,
    List<FoodScanResult>? todayScannedMeals,
    double? waterConsumedLiters,
    bool? isLoading,
    String? errorMessage,
    bool? isFromCache,
  }) {
    return DietDashboardState(
      dietPlan: dietPlan ?? this.dietPlan,
      todayScannedMeals: todayScannedMeals ?? this.todayScannedMeals,
      waterConsumedLiters: waterConsumedLiters ?? this.waterConsumedLiters,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}

class DietDashboardCubit extends Cubit<DietDashboardState> {
  final DietRepositoryV2 _repo;
  final HydrationSyncService? _hydrationService;
  final FoodScannerRepository? _scannerRepo;
  StreamSubscription<({String traineeId, double totalMl})>? _hydrationSub;
  String _activeTraineeId = '';

  DietDashboardCubit(
    this._repo, {
    HydrationSyncService? hydrationService,
    FoodScannerRepository? scannerRepo,
  })  : _hydrationService = hydrationService,
        _scannerRepo = scannerRepo,
        super(const DietDashboardState()) {
    _hydrationSub = _hydrationService?.updates.listen((event) {
      if (!isClosed &&
          _activeTraineeId.isNotEmpty &&
          event.traineeId == _activeTraineeId) {
        emit(
          state.copyWith(
            waterConsumedLiters: (event.totalMl / 1000.0).clamp(0.0, 10.0),
          ),
        );
      }
    });
  }

  Future<void> loadDietDashboard(String traineeId) async {
    _activeTraineeId = traineeId;
    emit(state.copyWith(isLoading: true, errorMessage: null));
    try {
      final res = await _repo.fetchDietPlanForTraineeWithStatus(traineeId);
      final waterMl = _hydrationService != null
          ? await _hydrationService.getTodayTotalMl(
              traineeId,
              syncFromCloud: true,
            )
          : state.waterConsumedLiters * 1000.0;
      final todayScans = await _loadTodayScans(traineeId);
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        dietPlan: res.plan,
        todayScannedMeals: todayScans,
        waterConsumedLiters: (waterMl / 1000.0).clamp(0.0, 10.0),
        isFromCache: res.isFromCache,
      ));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(
        isLoading: false,
        isFromCache: false,
        errorMessage: safeTr(
          'diet.dashboardLoadError',
          fallback:
              'تعذر الاتصال بالخادم لتحميل خطة التغذية، يرجى المحاولة مرة أخرى',
        ),
      ));
    }
  }

  Future<void> refreshScannedAndWater() async {
    if (_activeTraineeId.isEmpty) return;
    final waterMl = _hydrationService != null
        ? await _hydrationService.getTodayTotalMl(
            _activeTraineeId,
            syncFromCloud: false,
          )
        : state.waterConsumedLiters * 1000.0;
    final todayScans = await _loadTodayScans(_activeTraineeId);
    if (isClosed) return;
    emit(state.copyWith(
      todayScannedMeals: todayScans,
      waterConsumedLiters: (waterMl / 1000.0).clamp(0.0, 10.0),
    ));
  }

  Future<List<FoodScanResult>> _loadTodayScans(String traineeId) async {
    final repo = _scannerRepo;
    if (repo == null || traineeId.trim().isEmpty) return const [];
    final all = await repo.getHistory(traineeId: traineeId, syncFromCloud: true);
    final now = DateTime.now();
    return all.where((item) {
      final d = item.scannedAt.toLocal();
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).toList();
  }

  Future<void> toggleMeal(
      String traineeId, String mealId, bool isConsumed) async {
    if (state.dietPlan == null) return;

    final updatedMeals = state.dietPlan!.meals.map((m) {
      if (m.id == mealId) {
        return m.copyWith(isConsumed: isConsumed);
      }
      return m;
    }).toList();

    emit(state.copyWith(
      dietPlan: state.dietPlan!.copyWith(meals: updatedMeals),
    ));

    await _repo.toggleMealConsumed(
      mealId: mealId,
      traineeId: traineeId,
      isConsumed: isConsumed,
    );
  }

  Future<String?> addWater(double liters) async {
    final updated = (state.waterConsumedLiters + liters).clamp(0.0, 10.0);
    emit(state.copyWith(waterConsumedLiters: updated));

    if (_hydrationService != null && _activeTraineeId.isNotEmpty) {
      final res = await _hydrationService.logWater(
        traineeId: _activeTraineeId,
        rawVolumeMl: liters * 1000.0,
        labelAr: 'مياه (+${(liters * 1000).round()} مل)',
        sourceType: 'diet_dashboard',
      );
      return res.entry.id;
    }
    return null;
  }

  Future<void> undoWater(String entryId) async {
    if (_hydrationService == null || _activeTraineeId.isEmpty) return;
    final res = await _hydrationService.deleteEntry(
      traineeId: _activeTraineeId,
      entryId: entryId,
    );
    if (!isClosed) {
      emit(state.copyWith(
        waterConsumedLiters: (res.totalMl / 1000.0).clamp(0.0, 10.0),
      ));
    }
  }

  @override
  Future<void> close() {
    _hydrationSub?.cancel();
    return super.close();
  }
}
