import 'dart:io';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';

sealed class FoodScannerState {
  final List<FoodScanResult> history;
  final List<HydrationLogEntry> todayHydrationLogs;
  final DailyScannedNutritionSummary todayTotals;
  final TraineeDietContext? dietContext;
  final ScanMode selectedMode;
  final PlateSizeHint plateSizeHint;
  final ContainerSizeHint containerSizeHint;
  final Map<String, UsualPortionEntry> usualPortions;
  final AiScanQuotaInfo quota;
  final String userNote;
  final bool isCaptureExpanded;
  final bool isHistoryExpanded;

  const FoodScannerState({
    this.history = const [],
    this.todayHydrationLogs = const [],
    this.todayTotals = const DailyScannedNutritionSummary(),
    this.dietContext,
    this.selectedMode = ScanMode.plate,
    this.plateSizeHint = PlateSizeHint.medium,
    this.containerSizeHint = ContainerSizeHint.mediumPlate,
    this.usualPortions = const {},
    this.quota = const AiScanQuotaInfo(),
    this.userNote = '',
    this.isCaptureExpanded = true,
    this.isHistoryExpanded = false,
  });

  FoodScannerIdle toIdle({
    List<FoodScanResult>? history,
    DailyScannedNutritionSummary? todayTotals,
    TraineeDietContext? dietContext,
    Map<String, UsualPortionEntry>? usualPortions,
  }) =>
      FoodScannerIdle(
        history: history ?? this.history,
        todayHydrationLogs: todayHydrationLogs,
        todayTotals: todayTotals ?? this.todayTotals,
        dietContext: dietContext ?? this.dietContext,
        selectedMode: selectedMode,
        plateSizeHint: plateSizeHint,
        containerSizeHint: containerSizeHint,
        usualPortions: usualPortions ?? this.usualPortions,
        quota: quota,
        userNote: userNote,
        isCaptureExpanded: true,
        isHistoryExpanded: false,
      );

  FoodScannerAnalyzing toAnalyzing({
    required TraineeDietContext dietContext,
    required ScanMode mode,
    File? imageFile,
    String? statusLabel,
  }) =>
      FoodScannerAnalyzing(
        imageFile: imageFile,
        statusLabel: statusLabel,
        history: history,
        todayHydrationLogs: todayHydrationLogs,
        todayTotals: todayTotals,
        dietContext: dietContext,
        selectedMode: mode,
        plateSizeHint: plateSizeHint,
        containerSizeHint: containerSizeHint,
        usualPortions: usualPortions,
        quota: quota,
        userNote: userNote,
      );

  FoodScannerFailure toFailure({
    required String message,
    required TraineeDietContext dietContext,
    required ScanMode mode,
    File? imageFile,
    bool isQuotaExceeded = false,
    AiScanQuotaInfo? quota,
  }) =>
      FoodScannerFailure(
        message: message,
        imageFile: imageFile,
        isQuotaExceeded: isQuotaExceeded,
        history: history,
        todayHydrationLogs: todayHydrationLogs,
        todayTotals: todayTotals,
        dietContext: dietContext,
        selectedMode: mode,
        plateSizeHint: plateSizeHint,
        containerSizeHint: containerSizeHint,
        usualPortions: usualPortions,
        quota: quota ?? this.quota,
        userNote: userNote,
      );

  FoodScannerSuccess toSuccess({
    required FoodScanResult baseResult,
    required PlanMatchEvaluation? planEvaluation,
    required ScanMode mode,
    File? imageFile,
    List<FoodScanResult>? history,
    List<HydrationLogEntry>? hydrationLogs,
    DailyScannedNutritionSummary? todayTotals,
    TraineeDietContext? dietContext,
    Map<String, UsualPortionEntry>? usualPortions,
    AiScanQuotaInfo? quota,
    bool isSaved = false,
    bool consentForDataset = false,
  }) =>
      FoodScannerSuccess(
        baseResult: baseResult,
        portionMultiplier: 1.0,
        imageFile: imageFile,
        planEvaluation: planEvaluation,
        isSaved: isSaved,
        hasUnsavedChanges: !isSaved,
        consentForDataset: consentForDataset,
        history: history ?? this.history,
        todayHydrationLogs: hydrationLogs ?? todayHydrationLogs,
        todayTotals: todayTotals ?? this.todayTotals,
        dietContext: dietContext ?? this.dietContext,
        selectedMode: mode,
        plateSizeHint: plateSizeHint,
        containerSizeHint: baseResult.containerSizeHint,
        usualPortions: usualPortions ?? this.usualPortions,
        quota: quota ?? this.quota,
        userNote: userNote,
        isCaptureExpanded: false,
      );

  FoodScannerState copyWithShared({
    List<FoodScanResult>? history,
    List<HydrationLogEntry>? todayHydrationLogs,
    DailyScannedNutritionSummary? todayTotals,
    TraineeDietContext? dietContext,
    ScanMode? selectedMode,
    PlateSizeHint? plateSizeHint,
    ContainerSizeHint? containerSizeHint,
    Map<String, UsualPortionEntry>? usualPortions,
    AiScanQuotaInfo? quota,
    String? userNote,
    bool? isCaptureExpanded,
    bool? isHistoryExpanded,
    PlanMatchEvaluation? updatedEval,
  }) {
    final nextH = history ?? this.history;
    final nextHyd = todayHydrationLogs ?? this.todayHydrationLogs;
    final nextT = todayTotals ?? this.todayTotals;
    final nextC = dietContext ?? this.dietContext;
    final nextM = selectedMode ?? this.selectedMode;
    final nextP = plateSizeHint ?? this.plateSizeHint;
    final nextCS = containerSizeHint ?? this.containerSizeHint;
    final nextUP = usualPortions ?? this.usualPortions;
    final nextQ = quota ?? this.quota;
    final nextN = userNote ?? this.userNote;
    final nextE = isCaptureExpanded ?? this.isCaptureExpanded;
    final nextHE = isHistoryExpanded ?? this.isHistoryExpanded;

    return switch (this) {
      FoodScannerIdle() => FoodScannerIdle(
          history: nextH,
          todayHydrationLogs: nextHyd,
          todayTotals: nextT,
          dietContext: nextC,
          selectedMode: nextM,
          plateSizeHint: nextP,
          containerSizeHint: nextCS,
          usualPortions: nextUP,
          quota: nextQ,
          userNote: nextN,
          isCaptureExpanded: nextE,
          isHistoryExpanded: nextHE,
        ),
      FoodScannerAnalyzing(imageFile: final f, statusLabel: final lbl) =>
        FoodScannerAnalyzing(
          imageFile: f,
          statusLabel: lbl,
          history: nextH,
          todayHydrationLogs: nextHyd,
          todayTotals: nextT,
          dietContext: nextC,
          selectedMode: nextM,
          plateSizeHint: nextP,
          containerSizeHint: nextCS,
          usualPortions: nextUP,
          quota: nextQ,
          userNote: nextN,
          isCaptureExpanded: nextE,
          isHistoryExpanded: false,
        ),
      final FoodScannerSuccess s => s.copyWith(
          history: nextH,
          todayHydrationLogs: nextHyd,
          todayTotals: nextT,
          dietContext: nextC,
          selectedMode: nextM,
          plateSizeHint: nextP,
          containerSizeHint: nextCS,
          usualPortions: nextUP,
          quota: nextQ,
          userNote: nextN,
          isCaptureExpanded: nextE,
          isHistoryExpanded: nextHE,
          planEvaluation: updatedEval ?? s.planEvaluation,
        ),
      FoodScannerFailure(
        message: final msg,
        imageFile: final f,
        isQuotaExceeded: final qe,
      ) =>
        FoodScannerFailure(
          message: msg,
          imageFile: f,
          isQuotaExceeded: qe,
          history: nextH,
          todayHydrationLogs: nextHyd,
          todayTotals: nextT,
          dietContext: nextC,
          selectedMode: nextM,
          plateSizeHint: nextP,
          containerSizeHint: nextCS,
          usualPortions: nextUP,
          quota: nextQ,
          userNote: nextN,
          isCaptureExpanded: nextE,
          isHistoryExpanded: nextHE,
        ),
    };
  }
}

final class FoodScannerIdle extends FoodScannerState {
  const FoodScannerIdle({
    super.history,
    super.todayHydrationLogs,
    super.todayTotals,
    super.dietContext,
    super.selectedMode,
    super.plateSizeHint,
    super.containerSizeHint,
    super.usualPortions,
    super.quota,
    super.userNote,
    super.isCaptureExpanded = true,
    super.isHistoryExpanded = false,
  });
}

final class FoodScannerAnalyzing extends FoodScannerState {
  final File? imageFile;
  final String? statusLabel;

  const FoodScannerAnalyzing({
    this.imageFile,
    this.statusLabel,
    super.history,
    super.todayHydrationLogs,
    super.todayTotals,
    super.dietContext,
    super.selectedMode,
    super.plateSizeHint,
    super.containerSizeHint,
    super.usualPortions,
    super.quota,
    super.userNote,
    super.isCaptureExpanded = false,
    super.isHistoryExpanded = false,
  });
}

final class FoodScannerSuccess extends FoodScannerState {
  final FoodScanResult baseResult;
  final double portionMultiplier;
  final File? imageFile;
  final PlanMatchEvaluation? planEvaluation;
  final bool isAdoptingSwap;
  final bool isSaving;
  final bool isSaved;
  final bool hasUnsavedChanges;
  final bool consentForDataset;

  FoodScanResult get displayResult => baseResult.scaled(portionMultiplier);

  const FoodScannerSuccess({
    required this.baseResult,
    this.portionMultiplier = 1.0,
    this.imageFile,
    this.planEvaluation,
    this.isAdoptingSwap = false,
    this.isSaving = false,
    this.isSaved = false,
    this.hasUnsavedChanges = true,
    this.consentForDataset = false,
    super.history,
    super.todayHydrationLogs,
    super.todayTotals,
    super.dietContext,
    super.selectedMode,
    super.plateSizeHint,
    super.containerSizeHint,
    super.usualPortions,
    super.quota,
    super.userNote,
    super.isCaptureExpanded = false,
    super.isHistoryExpanded = false,
  });

  FoodScannerSuccess copyWith({
    FoodScanResult? baseResult,
    double? portionMultiplier,
    File? imageFile,
    PlanMatchEvaluation? planEvaluation,
    bool? isAdoptingSwap,
    bool? isSaving,
    bool? isSaved,
    bool? hasUnsavedChanges,
    bool? consentForDataset,
    List<FoodScanResult>? history,
    List<HydrationLogEntry>? todayHydrationLogs,
    DailyScannedNutritionSummary? todayTotals,
    TraineeDietContext? dietContext,
    ScanMode? selectedMode,
    PlateSizeHint? plateSizeHint,
    ContainerSizeHint? containerSizeHint,
    Map<String, UsualPortionEntry>? usualPortions,
    AiScanQuotaInfo? quota,
    String? userNote,
    bool? isCaptureExpanded,
    bool? isHistoryExpanded,
  }) =>
      FoodScannerSuccess(
        baseResult: baseResult ?? this.baseResult,
        portionMultiplier: portionMultiplier ?? this.portionMultiplier,
        imageFile: imageFile ?? this.imageFile,
        planEvaluation: planEvaluation ?? this.planEvaluation,
        isAdoptingSwap: isAdoptingSwap ?? this.isAdoptingSwap,
        isSaving: isSaving ?? this.isSaving,
        isSaved: isSaved ?? this.isSaved,
        hasUnsavedChanges: hasUnsavedChanges ?? this.hasUnsavedChanges,
        consentForDataset: consentForDataset ?? this.consentForDataset,
        history: history ?? this.history,
        todayHydrationLogs: todayHydrationLogs ?? this.todayHydrationLogs,
        todayTotals: todayTotals ?? this.todayTotals,
        dietContext: dietContext ?? this.dietContext,
        selectedMode: selectedMode ?? this.selectedMode,
        plateSizeHint: plateSizeHint ?? this.plateSizeHint,
        containerSizeHint: containerSizeHint ?? this.containerSizeHint,
        usualPortions: usualPortions ?? this.usualPortions,
        quota: quota ?? this.quota,
        userNote: userNote ?? this.userNote,
        isCaptureExpanded: isCaptureExpanded ?? this.isCaptureExpanded,
        isHistoryExpanded: isHistoryExpanded ?? this.isHistoryExpanded,
      );
}

final class FoodScannerFailure extends FoodScannerState {
  final String message;
  final File? imageFile;
  final bool isQuotaExceeded;

  const FoodScannerFailure({
    required this.message,
    this.imageFile,
    this.isQuotaExceeded = false,
    super.history,
    super.todayHydrationLogs,
    super.todayTotals,
    super.dietContext,
    super.selectedMode,
    super.plateSizeHint,
    super.containerSizeHint,
    super.usualPortions,
    super.quota,
    super.userNote,
    super.isCaptureExpanded = true,
    super.isHistoryExpanded = false,
  });
}
