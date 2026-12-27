import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/food_scanner/logic/food_scanner_cubit.dart';
import 'package:team_ar/features/food_scanner/logic/food_scanner_state.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanned_meal_history_card.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/dialogs/barcode_scanner_sheet.dart';
import 'package:team_ar/features/food_scanner/widgets/dialogs/macro_rescue_sheet.dart';
import 'package:team_ar/features/food_scanner/widgets/dialogs/verified_food_search_sheet.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/habitual_and_rescue_bar.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/nutrition_result_section.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/scanner_capture_section.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/scanner_status_sections.dart';

class FoodScannerScreen extends StatefulWidget {
  const FoodScannerScreen({super.key});

  @override
  State<FoodScannerScreen> createState() => _FoodScannerScreenState();
}

class _FoodScannerScreenState extends State<FoodScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
    context.read<FoodScannerCubit>().initialize();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickAndAnalyze(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      HapticFeedback.lightImpact();
      await context.read<FoodScannerCubit>().analyzeImage(File(picked.path));
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        safeTr(
          'foodScanner.pickerError',
          fallback: 'تعذر فتح الكاميرا أو معرض الصور',
          context: context,
        ),
        isError: true,
      );
    }
  }

  Future<void> _openBarcodeScanner() async {
    final code = await showBarcodeScannerSheet(context);
    if (code == null || code.isEmpty || !mounted) return;
    await context.read<FoodScannerCubit>().lookupAndLogBarcode(code);
  }

  Future<void> _openVerifiedFoodSearch({required bool addToExisting}) async {
    final picked = await showVerifiedFoodSearchSheet(
      context: context,
      title: addToExisting ? 'إضافة مكوّن ناقص للوجبة (مجاني)' : null,
    );
    if (picked == null || !mounted) return;
    final cubit = context.read<FoodScannerCubit>();
    if (addToExisting) {
      await cubit.addIngredientToCurrentScan(picked.entry, picked.grams);
    } else {
      await cubit.logFromVerifiedFood(picked.entry, picked.grams);
    }
  }

  Future<void> _logQuickWater(double ml) async {
    final cubit = context.read<FoodScannerCubit>();
    final entry = await cubit.logQuickWater(
      ml,
      labelAr: ml >= 1000
          ? 'زجاجة مياه (${(ml / 1000).toStringAsFixed(1)} لتر)'
          : 'مياه (+${ml.round()} مل)',
    );
    if (!mounted) return;
    _showSnack(
      'تمت إضافة +${ml.round()} مل لعدّاد المياه اليومي 💧',
      actionLabel: 'تراجع',
      onAction: () => cubit.undoWaterEntry(entry.id),
    );
  }

  Future<void> _deleteHistoryWithUndo(FoodScanResult item) async {
    final cubit = context.read<FoodScannerCubit>();
    await cubit.deleteHistoryItem(item.id);
    if (!mounted) return;
    _showSnack(
      'تم حذف «${item.mealNameAr}» من السجل',
      actionLabel: 'تراجع',
      onAction: () => cubit.undoDeleteHistoryItem(),
    );
  }

  void _showSnack(
    String message, {
    bool isError = false,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor:
            isError ? FoodScannerTokens.danger : FoodScannerTokens.navyDark,
        duration: const Duration(seconds: 4),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: Colors.amber,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FoodScannerTokens.canvas,
      appBar: AppBar(
        backgroundColor: FoodScannerTokens.surface,
        elevation: 0.5,
        leading: const AppBarBackButton(),
        centerTitle: true,
        title: Text(
          safeTr(
            'foodScanner.screenTitle',
            fallback: 'خبير التغذية والمياه بالكاميرا 📸',
            context: context,
          ),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15.5.sp,
            fontWeight: FontWeight.bold,
            color: FoodScannerTokens.inkPrimary,
          ),
        ),
      ),
      body: BlocBuilder<FoodScannerCubit, FoodScannerState>(
        builder: (context, state) {
          final cubit = context.read<FoodScannerCubit>();
          final isAnalyzing = state is FoodScannerAnalyzing;

          return SingleChildScrollView(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TodayBudgetBanner(
                  totals: state.todayTotals,
                  dietContext: state.dietContext,
                  quota: state.quota,
                  onQuickWaterTap: _logQuickWater,
                ),
                if (state is FoodScannerIdle) ...[
                  SizedBox(height: 10.h),
                  HabitualAndRescueBar(
                    history: state.history,
                    isDisabled: isAnalyzing,
                    onRepeatHabitualTap: (meal) async {
                      await cubit.repeatHistoryMeal(meal);
                      if (!mounted) return;
                      _showSnack('تم تسجيل «${meal.mealNameAr}» بلمسة واحدة مجاناً ⚡');
                    },
                    onMacroRescueTap: () async {
                      final picked = await showMacroRescueSheet(
                        context: context,
                        todayTotals: state.todayTotals,
                        dietContext: state.dietContext,
                      );
                      if (picked == null || !mounted) return;
                      await cubit.logFromVerifiedFood(
                        picked.primaryEntry,
                        picked.primaryGrams,
                      );
                      if (picked.sideEntry != null && picked.sideGrams > 0 && mounted) {
                        await cubit.addIngredientToCurrentScan(
                          picked.sideEntry!,
                          picked.sideGrams,
                        );
                      }
                    },
                  ),
                ],
                SizedBox(height: 12.h),
                ScannerCaptureSection(
                  selectedMode: state.selectedMode,
                  plateSizeHint: state.plateSizeHint,
                  isDisabled: isAnalyzing,
                  isExpanded: state.isCaptureExpanded,
                  noteController: _noteController,
                  onModeChanged: cubit.setScanMode,
                  onPlateSizeChanged: cubit.setPlateSizeHint,
                  onNoteChanged: cubit.setUserNote,
                  onToggleExpand: cubit.toggleCaptureExpanded,
                  onCameraTap: () => _pickAndAnalyze(ImageSource.camera),
                  onGalleryTap: () => _pickAndAnalyze(ImageSource.gallery),
                  onBarcodeTap: _openBarcodeScanner,
                  onSearchDbTap: () =>
                      _openVerifiedFoodSearch(addToExisting: false),
                  onQuickWaterTap: _logQuickWater,
                ),
                SizedBox(height: 12.h),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: switch (state) {
                    FoodScannerIdle() => KeyedSubtree(
                        key: const ValueKey('idle'),
                        child: EmptyInstructionCard(
                          hasHistory: state.history.isNotEmpty,
                        ),
                      ),
                    FoodScannerAnalyzing() => KeyedSubtree(
                        key: const ValueKey('analyzing'),
                        child: AnalyzingShimmerCard(
                          imageFile: state.imageFile,
                          statusLabel: state.statusLabel,
                        ),
                      ),
                    FoodScannerFailure(
                      message: final msg,
                      imageFile: final img,
                      isQuotaExceeded: final qe,
                    ) =>
                      KeyedSubtree(
                        key: const ValueKey('failure'),
                        child: ScanErrorCard(
                          message: msg,
                          isQuotaExceeded: qe,
                          onRetry: img != null
                              ? () => cubit.analyzeImage(img)
                              : null,
                          onBarcodeTap: _openBarcodeScanner,
                          onSearchDbTap: () =>
                              _openVerifiedFoodSearch(addToExisting: false),
                          onQuickWaterTap: () => _logQuickWater(500),
                        ),
                      ),
                    FoodScannerSuccess() => KeyedSubtree(
                        key: ValueKey('success_${state.baseResult.id}'),
                        child: NutritionResultSection(
                          result: state.displayResult,
                          portionMultiplier: state.portionMultiplier,
                          imageFile: state.imageFile,
                          planEvaluation: state.planEvaluation,
                          dietContext: state.dietContext,
                          isAdoptingSwap: state.isAdoptingSwap,
                          onPortionChanged: cubit.setPortionMultiplier,
                          onToggleQuickAdjustment: cubit.toggleQuickAdjustment,
                          onEditIngredientGrams: cubit.updateIngredientGrams,
                          onRemoveIngredient: cubit.removeIngredient,
                          onAddMissingIngredient: () =>
                              _openVerifiedFoodSearch(addToExisting: true),
                          onAdoptMeal: cubit.adoptAsMealReplacement,
                        ),
                      ),
                  },
                ),
                // Hide previous meals automatically while analyzing or displaying a scanned meal
                // so the screen stays completely clean and focused on the current meal.
                if (state.history.isNotEmpty && state is! FoodScannerAnalyzing) ...[
                  if (state is FoodScannerIdle || state.isHistoryExpanded) ...[
                    SizedBox(height: 18.h),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            safeTr(
                              'foodScanner.historyHeader',
                              args: [state.history.length.toString()],
                              fallback:
                                  'سجلي الخاص (${state.history.length})',
                              context: context,
                            ),
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                              color: FoodScannerTokens.inkPrimary,
                            ),
                          ),
                        ),
                        if (state is! FoodScannerIdle)
                          TextButton.icon(
                            onPressed: () => cubit.toggleHistoryExpanded(false),
                            icon: const Icon(Icons.visibility_off_outlined, size: 17),
                            label: const Text(
                              'إخفاء',
                              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    ...state.history.map(
                      (item) => ScannedMealHistoryCard(
                        item: item,
                        onTap: () => cubit.selectHistoryItem(item),
                        onRepeat: () async {
                          await cubit.repeatHistoryMeal(item);
                          if (!mounted) return;
                          _showSnack(
                            'تم تسجيل «${item.mealNameAr}» لليوم مجاناً ⚡',
                          );
                        },
                        onDelete: () => _deleteHistoryWithUndo(item),
                      ),
                    ),
                  ] else ...[
                    SizedBox(height: 14.h),
                    OutlinedButton.icon(
                      onPressed: () => cubit.toggleHistoryExpanded(true),
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: Text(
                        'عرض سجلي السابق (${state.history.length})',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: FoodScannerTokens.navyDark,
                        side: const BorderSide(color: FoodScannerTokens.borderSubtle),
                        minimumSize: Size(double.infinity, 44.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
