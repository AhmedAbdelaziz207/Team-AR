import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/logic/food_scanner_state.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/repos/food_scanner_repository.dart';
import 'package:team_ar/features/food_scanner/services/diet_plan_matcher_service.dart';
import 'package:team_ar/features/food_scanner/services/food_scan_context_reconciler.dart';
import 'package:team_ar/features/food_scanner/services/hydration_sync_service.dart';
import 'package:team_ar/features/food_scanner/services/trainee_diet_context_loader.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';

class FoodScannerCubit extends Cubit<FoodScannerState> {
  final FoodScannerRepository _repo;
  final TraineeDietContextLoader _contextLoader;
  final HydrationSyncService _hydrationService;
  final Map<String, FoodScanResult> _originalAiScans = {};
  FoodScanResult? _lastDeletedScan;

  FoodScannerCubit(this._repo, this._contextLoader, this._hydrationService)
      : super(const FoodScannerIdle());

  Future<void> initialize() async {
    // Resolve active user context FIRST so history is strictly scoped to THIS user.
    final dietContext = await _contextLoader.loadActiveContext();
    if (isClosed) return;

    final localRes = await Future.wait([
      _repo.getHistory(traineeId: dietContext.traineeId, syncFromCloud: false),
      _hydrationService.getTodayEntries(
        dietContext.traineeId,
        syncFromCloud: false,
      ),
    ]);
    if (isClosed) return;
    _emitSyncedShared(
      baseContext: dietContext,
      history: localRes[0] as List<FoodScanResult>,
      hydrationLogs: localRes[1] as List<HydrationLogEntry>,
    );

    if (dietContext.traineeId.isEmpty) return;

    final cloudRes = await Future.wait([
      _repo.getHistory(traineeId: dietContext.traineeId, syncFromCloud: true),
      _hydrationService.getTodayEntries(dietContext.traineeId, syncFromCloud: true),
      _repo.fetchDailyQuota(traineeId: dietContext.traineeId, role: dietContext.role),
    ]);
    if (isClosed) return;
    _emitSyncedShared(
      baseContext: dietContext,
      history: cloudRes[0] as List<FoodScanResult>,
      hydrationLogs: cloudRes[1] as List<HydrationLogEntry>,
      quota: cloudRes[2] as AiScanQuotaInfo?,
    );
  }

  Future<void> loadHistory() => initialize();

  void setScanMode(ScanMode mode) {
    if (state is FoodScannerAnalyzing || state.selectedMode == mode) return;
    emit(state.copyWithShared(selectedMode: mode, isCaptureExpanded: true));
  }

  void setPlateSizeHint(PlateSizeHint hint) {
    if (state is FoodScannerAnalyzing || state.plateSizeHint == hint) return;
    emit(state.copyWithShared(plateSizeHint: hint));
  }

  void setUserNote(String note) {
    if (state is FoodScannerAnalyzing || state.userNote == note) return;
    emit(state.copyWithShared(userNote: note));
  }

  void toggleCaptureExpanded([bool? expanded]) {
    if (state is FoodScannerAnalyzing) return;
    emit(state.copyWithShared(isCaptureExpanded: expanded ?? !state.isCaptureExpanded));
  }

  void toggleHistoryExpanded([bool? expanded]) {
    if (state is FoodScannerAnalyzing) return;
    emit(state.copyWithShared(isHistoryExpanded: expanded ?? !state.isHistoryExpanded));
  }

  Future<HydrationLogEntry> logQuickWater(
    double ml, {
    String labelAr = 'مياه نقيّة',
    DrinkType drinkType = DrinkType.pureWater,
  }) async {
    final ctx = state.dietContext ?? await _contextLoader.loadActiveContext();
    final res = await _hydrationService.logWater(
      traineeId: ctx.traineeId,
      rawVolumeMl: ml,
      drinkType: drinkType,
      labelAr: labelAr,
      sourceType: 'quick_tap',
    );
    if (!isClosed) {
      _emitSyncedShared(baseContext: ctx, history: state.history, hydrationLogs: res.entries);
    }
    return res.entry;
  }

  Future<void> undoWaterEntry(String entryId) async {
    final ctx = state.dietContext;
    if (ctx == null) return;
    final res = await _hydrationService.deleteEntry(traineeId: ctx.traineeId, entryId: entryId);
    if (!isClosed) {
      _emitSyncedShared(baseContext: ctx, history: state.history, hydrationLogs: res.entries);
    }
  }

  Future<bool> lookupAndLogBarcode(String barcode) async {
    if (state is FoodScannerAnalyzing) return false;
    final ctx = state.dietContext ?? await _contextLoader.loadActiveContext();
    if (isClosed) return false;

    emit(state.toAnalyzing(
      dietContext: ctx,
      mode: ScanMode.label,
      statusLabel: safeTr(
        'foodScanner.lookingUpBarcode',
        fallback: 'جاري قراءة بطاقة المنتج الموثّقة بالباركود...',
      ),
    ));

    final found = await _repo.lookupBarcode(barcode);
    if (isClosed) return false;
    if (found == null) {
      emit(state.toFailure(
        message: safeTr(
          'foodScanner.barcodeNotFound',
          fallback:
              'الباركود غير مسجّل بعد في القاعدة العالمية — صوّر جدول القيم الغذائية مباشرةً ليتم قراءته بدقة ~98%!',
        ),
        dietContext: ctx,
        mode: ScanMode.label,
      ));
      return false;
    }

    await _finalizeAndEmitScan(rawResult: found, dietContext: ctx, selectedMode: found.scanMode);
    return true;
  }

  Future<void> logFromVerifiedFood(VerifiedFoodEntry entry, double grams) async {
    if (state is FoodScannerAnalyzing) return;
    final ctx = state.dietContext ?? await _contextLoader.loadActiveContext();
    if (isClosed) return;
    final result = entry.toVerifiedScanResult(customGrams: grams);
    await _finalizeAndEmitScan(rawResult: result, dietContext: ctx, selectedMode: result.scanMode);
  }

  Future<void> repeatHistoryMeal(FoodScanResult template) async {
    if (state is FoodScannerAnalyzing) return;
    final ctx = state.dietContext ?? await _contextLoader.loadActiveContext();
    if (isClosed) return;
    final now = DateTime.now();
    final cloned = template.copyWith(
      id: 'rep_${now.microsecondsSinceEpoch}',
      sourceType: ScanSourceType.repeatMeal,
      adoptedAsMealId: null,
      adoptedAsMealLabel: null,
      isSynced: false,
      scannedAt: now,
    );
    await _finalizeAndEmitScan(
      rawResult: cloned,
      dietContext: ctx,
      selectedMode: cloned.scanMode,
      imageFile: FoodScanContextReconciler.resolveExistingImage(cloned.imagePath),
    );
  }

  Future<void> analyzeImage(File imageFile) async {
    if (state is FoodScannerAnalyzing) return;
    final mode = state.selectedMode;
    final ctx = state.dietContext ?? await _contextLoader.loadActiveContext();
    if (isClosed) return;
    emit(state.toAnalyzing(dietContext: ctx, mode: mode, imageFile: imageFile));

    try {
      final response = await _repo.analyzeFoodPhotoWithQuota(
        imageFile,
        scanMode: mode,
        plateSizeHint: state.plateSizeHint,
        userNote: state.userNote,
        traineeContext: ctx,
        autoSave: false,
      );
      if (isClosed) return;
      if (!response.result.sourceType.isZeroAi) {
        _originalAiScans[response.result.id] = response.result;
      }
      await _finalizeAndEmitScan(
        rawResult: response.result,
        dietContext: ctx,
        selectedMode: mode,
        imageFile: imageFile,
        updatedQuota: response.quota,
      );
    } on FoodScannerException catch (e) {
      if (isClosed) return;
      emit(state.toFailure(
        message: e.message,
        dietContext: ctx,
        mode: mode,
        imageFile: imageFile,
        isQuotaExceeded: e.isQuotaExceeded,
        quota: e.quota,
      ));
    } catch (_) {
      if (isClosed) return;
      emit(state.toFailure(
        message: safeTr('foodScanner.unexpectedAnalyzeError', fallback: 'حدث خطأ غير متوقع أثناء تحليل الصورة'),
        dietContext: ctx,
        mode: mode,
        imageFile: imageFile,
      ));
    }
  }

  Future<void> setPortionMultiplier(double factor) async {
    final s = state;
    if (s is! FoodScannerSuccess) return;
    await _persistCalibratedResult(current: s, calibratedBase: s.baseResult, portionMultiplier: factor);
  }

  Future<void> toggleQuickAdjustment(String adjustmentId) async {
    final s = state;
    if (s is! FoodScannerSuccess) return;
    await _persistCalibratedResult(
      current: s,
      calibratedBase: FoodScanContextReconciler.toggleQuickAdjustmentOnBase(s.baseResult, adjustmentId),
      portionMultiplier: s.portionMultiplier,
    );
  }

  Future<void> updateIngredientGrams(int index, double grams) async {
    final s = state;
    if (s is! FoodScannerSuccess) return;
    final next = FoodScanContextReconciler.updateItemGramsOnVisible(s.displayResult, index, grams);
    if (next != null) await _persistCalibratedResult(current: s, calibratedBase: next, portionMultiplier: 1.0);
  }

  Future<void> addIngredientToCurrentScan(VerifiedFoodEntry entry, double grams) async {
    final s = state;
    if (s is! FoodScannerSuccess) return;
    final next = FoodScanContextReconciler.addVerifiedItemOnVisible(s.displayResult, entry, grams);
    await _persistCalibratedResult(current: s, calibratedBase: next, portionMultiplier: 1.0);
  }

  Future<void> removeIngredient(int index) async {
    final s = state;
    if (s is! FoodScannerSuccess) return;
    final next = FoodScanContextReconciler.removeItemOnVisible(s.displayResult, index);
    if (next != null) await _persistCalibratedResult(current: s, calibratedBase: next, portionMultiplier: 1.0);
  }

  Future<void> adoptAsMealReplacement(PlanMealSlot slot) async {
    final current = state;
    if (current is! FoodScannerSuccess || current.isAdoptingSwap) return;
    emit(current.copyWith(isAdoptingSwap: true));

    final ctx = current.dietContext;
    final traineeId = ctx?.traineeId ?? '';
    final adopted = await _repo.adoptScanAsPlanMeal(
      scan: current.displayResult,
      slot: slot,
      traineeId: traineeId,
    );
    if (!adopted.sourceType.isZeroAi) {
      final orig = _originalAiScans[adopted.id] ?? current.baseResult;
      final isCoach = ctx?.isCoachOrAdmin ?? false;
      _repo.submitLearningFeedback(
        originalAi: orig,
        calibrated: adopted,
        traineeId: traineeId,
        actorRole: ctx?.role,
        eventType: isCoach
            ? 'coach_verified'
            : (adopted.isCalibratedByUser ? 'meal_calibrate' : 'accurate_confirm'),
        plateSizeHint: current.plateSizeHint,
      );
    }
    if (isClosed) return;

    final refreshedCtx = await _contextLoader.loadActiveContext();
    final updatedHistory = await _repo.getHistory(traineeId: traineeId, syncFromCloud: false);
    if (isClosed) return;
    final waterMl = HydrationSyncService.sumEffectiveMl(current.todayHydrationLogs);
    emit(current.copyWith(
      baseResult: adopted,
      portionMultiplier: 1.0,
      planEvaluation: DietPlanMatcherService.evaluate(scan: adopted, context: refreshedCtx),
      isAdoptingSwap: false,
      history: updatedHistory,
      todayTotals: _repo.computeTodayTotals(updatedHistory, todayWaterMl: waterMl),
      dietContext: refreshedCtx,
    ));
  }

  void selectHistoryItem(FoodScanResult item) {
    emit(state.toSuccess(
      baseResult: item,
      planEvaluation: FoodScanContextReconciler.evaluateIfAvailable(item, state.dietContext),
      mode: item.scanMode,
      imageFile: FoodScanContextReconciler.resolveExistingImage(item.imagePath),
    ));
  }

  Future<FoodScanResult?> deleteHistoryItem(String id) async {
    _lastDeletedScan = state.history.cast<FoodScanResult?>().firstWhere((e) => e?.id == id, orElse: () => null);
    final updated = await _repo.deleteHistoryItem(id, traineeId: state.dietContext?.traineeId);
    if (isClosed) return _lastDeletedScan;

    final waterMl = HydrationSyncService.sumEffectiveMl(state.todayHydrationLogs);
    final totals = _repo.computeTodayTotals(updated, todayWaterMl: waterMl);
    final liveCtx = FoodScanContextReconciler.recomputeLiveContext(
      base: state.dietContext,
      history: updated,
      hydrationLogs: state.todayHydrationLogs,
    );
    final current = state;
    if (current is FoodScannerSuccess && current.baseResult.id != id) {
      emit(current.copyWith(history: updated, todayTotals: totals, dietContext: liveCtx));
    } else {
      emit(state.toIdle(history: updated, todayTotals: totals, dietContext: liveCtx));
    }
    return _lastDeletedScan;
  }

  Future<void> undoDeleteHistoryItem() async {
    final item = _lastDeletedScan;
    if (item == null) return;
    _lastDeletedScan = null;
    final updated = await _repo.saveToHistory(item.copyWith(isSynced: false), traineeId: state.dietContext?.traineeId);
    if (isClosed) return;
    _emitSyncedShared(baseContext: state.dietContext, history: updated, hydrationLogs: state.todayHydrationLogs);
  }

  void resetToIdle() => emit(state.toIdle());

  Future<void> _finalizeAndEmitScan({
    required FoodScanResult rawResult,
    required TraineeDietContext dietContext,
    required ScanMode selectedMode,
    File? imageFile,
    AiScanQuotaInfo? updatedQuota,
  }) async {
    final pack = FoodScanContextReconciler.stampWithEvaluation(
      scan: rawResult,
      context: dietContext,
    );
    final updatedHistory = await _repo.saveToHistory(pack.stamped, traineeId: dietContext.traineeId);
    if (isClosed) return;

    List<HydrationLogEntry> hydrationLogs = state.todayHydrationLogs;
    if (pack.stamped.effectiveHydrationMl > 0) {
      final hydRes = await _hydrationService.logWater(
        traineeId: dietContext.traineeId,
        rawVolumeMl: pack.stamped.waterMl,
        drinkType: pack.stamped.drinkType ?? DrinkType.pureWater,
        hydrationFactor: pack.stamped.hydrationFactor,
        labelAr: pack.stamped.mealNameAr,
        sourceType: pack.stamped.sourceType.apiValue,
        calories: pack.stamped.totalCalories,
        sugarG: pack.stamped.sugarG,
      );
      hydrationLogs = hydRes.entries;
      if (isClosed) return;
    }

    final liveCtx = FoodScanContextReconciler.recomputeLiveContext(
      base: dietContext,
      history: updatedHistory,
      hydrationLogs: hydrationLogs,
    );
    final totalWaterMl = HydrationSyncService.sumEffectiveMl(hydrationLogs);

    emit(state.toSuccess(
      baseResult: pack.stamped,
      planEvaluation: pack.evaluation,
      mode: selectedMode,
      imageFile: imageFile,
      history: updatedHistory,
      hydrationLogs: hydrationLogs,
      todayTotals: _repo.computeTodayTotals(updatedHistory, todayWaterMl: totalWaterMl),
      dietContext: liveCtx,
      quota: updatedQuota,
    ));
  }

  Future<void> _persistCalibratedResult({
    required FoodScannerSuccess current,
    required FoodScanResult calibratedBase,
    required double portionMultiplier,
  }) async {
    final nextDisplay = calibratedBase.scaled(portionMultiplier);
    final eval = FoodScanContextReconciler.evaluateIfAvailable(nextDisplay, current.dietContext);
    final stampedBase = calibratedBase.copyWith(
      planMatchStatus: eval?.status ?? calibratedBase.planMatchStatus,
      matchedMealLabel: eval?.bestMealSlot?.labelAr ?? calibratedBase.matchedMealLabel,
    );
    emit(current.copyWith(baseResult: stampedBase, portionMultiplier: portionMultiplier, planEvaluation: eval));

    final toSave = stampedBase.scaled(portionMultiplier).copyWith(isSynced: false);
    if (!toSave.sourceType.isZeroAi) {
      final orig = _originalAiScans[toSave.id] ?? current.baseResult;
      final isCoach = current.dietContext?.isCoachOrAdmin ?? false;
      _repo.submitLearningFeedback(
        originalAi: orig,
        calibrated: toSave,
        traineeId: current.dietContext?.traineeId ?? '',
        actorRole: current.dietContext?.role,
        eventType: isCoach ? 'coach_verified' : 'meal_calibrate',
        plateSizeHint: current.plateSizeHint,
      );
    }
    final updatedHistory = await _repo.saveToHistory(toSave, traineeId: current.dietContext?.traineeId);
    if (isClosed) return;

    final latest = state;
    if (latest is FoodScannerSuccess && latest.baseResult.id == stampedBase.id) {
      final liveCtx = FoodScanContextReconciler.recomputeLiveContext(
        base: latest.dietContext,
        history: updatedHistory,
        hydrationLogs: latest.todayHydrationLogs,
      );
      final waterMl = HydrationSyncService.sumEffectiveMl(latest.todayHydrationLogs);
      emit(latest.copyWith(
        history: updatedHistory,
        dietContext: liveCtx,
        todayTotals: _repo.computeTodayTotals(updatedHistory, todayWaterMl: waterMl),
      ));
    }
  }

  void _emitSyncedShared({
    required TraineeDietContext? baseContext,
    required List<FoodScanResult> history,
    required List<HydrationLogEntry> hydrationLogs,
    AiScanQuotaInfo? quota,
  }) {
    final liveCtx = FoodScanContextReconciler.recomputeLiveContext(
      base: baseContext,
      history: history,
      hydrationLogs: hydrationLogs,
    );
    final waterMl = HydrationSyncService.sumEffectiveMl(hydrationLogs);
    final s = state;
    final eval = s is FoodScannerSuccess
        ? FoodScanContextReconciler.evaluateIfAvailable(s.displayResult, liveCtx)
        : null;
    emit(state.copyWithShared(
      dietContext: liveCtx,
      history: history,
      todayHydrationLogs: hydrationLogs,
      todayTotals: _repo.computeTodayTotals(history, todayWaterMl: waterMl),
      quota: quota,
      updatedEval: eval,
    ));
  }
}
