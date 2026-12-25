import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/nutrition_header_and_macros_card.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/verdict_and_plan_cards.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/health_verdict_section.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/ingredients_calibration_section.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/plan_match_section.dart';

/// V3 Progressive-Disclosure Nutrition Result Section:
/// 1) Above-the-fold Hero Decision Card
/// 2) Immediate Allergy Danger Banner (never hidden in tabs)
/// 3) 3 Focused Tabs: Ingredients & Calibration | Plan Match | Deep Health Details.
class NutritionResultSection extends StatefulWidget {
  final FoodScanResult result;
  final double portionMultiplier;
  final File? imageFile;
  final PlanMatchEvaluation? planEvaluation;
  final TraineeDietContext? dietContext;
  final bool isAdoptingSwap;
  final ValueChanged<double> onPortionChanged;
  final ValueChanged<String> onToggleQuickAdjustment;
  final void Function(int index, double grams) onEditIngredientGrams;
  final ValueChanged<int> onRemoveIngredient;
  final VoidCallback onAddMissingIngredient;
  final ValueChanged<PlanMealSlot> onAdoptMeal;

  const NutritionResultSection({
    super.key,
    required this.result,
    required this.portionMultiplier,
    this.imageFile,
    required this.planEvaluation,
    required this.dietContext,
    required this.isAdoptingSwap,
    required this.onPortionChanged,
    required this.onToggleQuickAdjustment,
    required this.onEditIngredientGrams,
    required this.onRemoveIngredient,
    required this.onAddMissingIngredient,
    required this.onAdoptMeal,
  });

  @override
  State<NutritionResultSection> createState() => _NutritionResultSectionState();
}

class _NutritionResultSectionState extends State<NutritionResultSection> {
  static const List<double> _portionOptions = [0.5, 1.0, 1.5, 2.0];
  int _activeTab = 0;

  @override
  Widget build(BuildContext context) {
    final allAllergens = <String>{
      ...widget.result.allergyWarnings,
      ...(widget.planEvaluation?.detectedAllergens ?? const <String>[]),
    }.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScannedMealHeaderCard(
          result: widget.result,
          evaluation: widget.planEvaluation,
          dietContext: widget.dietContext,
          imageFile: widget.imageFile,
        ),
        if (allAllergens.isNotEmpty) ...[
          SizedBox(height: 10.h),
          AllergyDangerBanner(allergens: allAllergens),
        ],
        SizedBox(height: 12.h),
        _ResultTabSwitcher(
          activeIndex: _activeTab,
          ingredientsCount: widget.result.items.length,
          hasPlan: widget.planEvaluation != null &&
              widget.planEvaluation!.status != PlanMatchStatus.noPlan,
          onChanged: (idx) {
            HapticFeedback.selectionClick();
            setState(() => _activeTab = idx);
          },
        ),
        SizedBox(height: 12.h),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: switch (_activeTab) {
            0 => KeyedSubtree(
                key: const ValueKey('tab_ingredients'),
                child: IngredientsCalibrationSection(
                  result: widget.result,
                  portionOptions: _portionOptions,
                  portionMultiplier: widget.portionMultiplier,
                  onPortionChanged: widget.onPortionChanged,
                  onToggleQuickAdjustment: widget.onToggleQuickAdjustment,
                  onEditIngredientGrams: widget.onEditIngredientGrams,
                  onRemoveIngredient: widget.onRemoveIngredient,
                  onAddMissingIngredient: widget.onAddMissingIngredient,
                ),
              ),
            1 => KeyedSubtree(
                key: const ValueKey('tab_plan'),
                child: widget.planEvaluation != null
                    ? PlanMatchSection(
                        result: widget.result,
                        evaluation: widget.planEvaluation!,
                        dietContext: widget.dietContext,
                        isAdopting: widget.isAdoptingSwap,
                        onAdoptMeal: widget.onAdoptMeal,
                      )
                    : _EmptyPlanInfo(),
              ),
            _ => KeyedSubtree(
                key: const ValueKey('tab_details'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExtendedMacrosGrid(result: widget.result),
                    SizedBox(height: 12.h),
                    HealthVerdictSection(
                      result: widget.result,
                      detectedAllergens: allAllergens,
                    ),
                    if (widget.result.coachTipAr.isNotEmpty) ...[
                      SizedBox(height: 12.h),
                      _CoachTipBanner(tip: widget.result.coachTipAr),
                    ],
                  ],
                ),
              ),
          },
        ),
      ],
    );
  }
}

class _ResultTabSwitcher extends StatelessWidget {
  final int activeIndex;
  final int ingredientsCount;
  final bool hasPlan;
  final ValueChanged<int> onChanged;

  const _ResultTabSwitcher({
    required this.activeIndex,
    required this.ingredientsCount,
    required this.hasPlan,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final labels = [
      'المكونات ($ingredientsCount)',
      hasPlan ? 'خطتك 🎯' : 'الميزانية',
      'التفاصيل',
    ];
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surfaceSubtle,
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        children: List.generate(labels.length, (idx) {
          final selected = idx == activeIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(vertical: 9.h),
                decoration: BoxDecoration(
                  color: selected ? FoodScannerTokens.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  labels[idx],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                    color: selected
                        ? FoodScannerTokens.navyDark
                        : FoodScannerTokens.inkMuted,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _CoachTipBanner extends StatelessWidget {
  final String tip;

  const _CoachTipBanner({required this.tip});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.successBg,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: FoodScannerTokens.success.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.tips_and_updates_rounded, color: FoodScannerTokens.success),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              tip,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF065F46),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlanInfo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surface,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: FoodScannerTokens.borderSubtle),
      ),
      child: Text(
        'لا توجد خطة وجبات نشطة مرتبطة بحسابك حالياً — سيتم تفعيل المطابقة الفورية بمجرد إضافة خطتك الغذائية.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12.sp,
          color: FoodScannerTokens.inkSecondary,
        ),
      ),
    );
  }
}
