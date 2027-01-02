import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/nutrition_header_and_macros_card.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/verdict_and_plan_cards.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/health_verdict_section.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/ingredients_calibration_section.dart';
import 'package:team_ar/features/food_scanner/widgets/sections/plan_match_section.dart';

/// Progressive-Disclosure Result Layout (10/10 UX):
/// 1) Allergy Danger Banner (ONLY once, never hidden when present)
/// 2) Compact Light Hero Summary (calorie range + unified macros + confidence tier)
/// 3) Editable Ingredients + Container Size Question (visible WITHOUT scrolling!)
/// 4) Collapsed Details & Plan Match (`ExpansionTile` inside single `ScannerCard`).
class NutritionResultSection extends StatelessWidget {
  final FoodScanResult result;
  final double portionMultiplier;
  final File? imageFile;
  final PlanMatchEvaluation? planEvaluation;
  final TraineeDietContext? dietContext;
  final Map<String, UsualPortionEntry> usualPortions;
  final bool isAdoptingSwap;
  final bool consentForDataset;
  final ValueChanged<bool>? onConsentChanged;
  final ValueChanged<ContainerSizeHint> onContainerSizeChanged;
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
    this.usualPortions = const {},
    required this.isAdoptingSwap,
    this.consentForDataset = false,
    this.onConsentChanged,
    required this.onContainerSizeChanged,
    required this.onPortionChanged,
    required this.onToggleQuickAdjustment,
    required this.onEditIngredientGrams,
    required this.onRemoveIngredient,
    required this.onAddMissingIngredient,
    required this.onAdoptMeal,
  });

  @override
  Widget build(BuildContext context) {
    final allAllergens = <String>{
      ...result.allergyWarnings,
      ...(planEvaluation?.detectedAllergens ?? const <String>[]),
    }.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (allAllergens.isNotEmpty) ...[
          AllergyDangerBanner(allergens: allAllergens),
          SizedBox(height: 12.h),
        ],
        ScannedMealHeaderCard(
          result: result,
          evaluation: planEvaluation,
          dietContext: dietContext,
          imageFile: imageFile,
        ),
        SizedBox(height: 12.h),
        IngredientsCalibrationSection(
          result: result,
          portionMultiplier: portionMultiplier,
          usualPortions: usualPortions,
          onContainerSizeChanged: onContainerSizeChanged,
          onPortionChanged: onPortionChanged,
          onToggleQuickAdjustment: onToggleQuickAdjustment,
          onEditIngredientGrams: onEditIngredientGrams,
          onRemoveIngredient: onRemoveIngredient,
          onAddMissingIngredient: onAddMissingIngredient,
        ),
        SizedBox(height: 12.h),
        ScannerCard(
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: false,
              tilePadding:
                  EdgeInsets.symmetric(horizontal: 16.w, vertical: 2.h),
              childrenPadding:
                  EdgeInsets.fromLTRB(14.w, 0, 14.w, 14.h),
              iconColor: FoodScannerTokens.primary,
              collapsedIconColor: FoodScannerTokens.inkMuted,
              title: Text(
                'التفاصيل ومطابقة الخطة',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                  color: FoodScannerTokens.inkPrimary,
                ),
              ),
              subtitle: Text(
                'الألياف، الدهون المشبعة، الصوديوم، التقييم الصحي وخطة الكابتن',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5.sp,
                  color: FoodScannerTokens.inkMuted,
                ),
              ),
              children: [
                ExtendedMacrosGrid(result: result),
                if (planEvaluation != null &&
                    planEvaluation!.status != PlanMatchStatus.noPlan) ...[
                  SizedBox(height: 12.h),
                  PlanMatchSection(
                    result: result,
                    evaluation: planEvaluation!,
                    dietContext: dietContext,
                    isAdopting: isAdoptingSwap,
                    onAdoptMeal: onAdoptMeal,
                  ),
                ],
                SizedBox(height: 12.h),
                HealthVerdictSection(
                  result: result,
                  detectedAllergens: allAllergens,
                  showAllergyBanner: false,
                ),
                if (result.coachTipAr.isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  _CoachTipRow(tip: result.coachTipAr),
                ],
                if (!result.sourceType.isZeroAi && onConsentChanged != null) ...[
                  SizedBox(height: 12.h),
                  _DatasetConsentToggle(
                    value: consentForDataset,
                    onChanged: onConsentChanged!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DatasetConsentToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _DatasetConsentToggle({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: FoodScannerTokens.canvas,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FoodScannerTokens.controlRadius),
        side: const BorderSide(color: FoodScannerTokens.borderSubtle),
      ),
      child: SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 2.h),
        activeThumbColor: FoodScannerTokens.primary,
        value: value,
        onChanged: onChanged,
        title: Text(
          'المساهمة لتحسين دقة التحليل (اختياري)',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            color: FoodScannerTokens.inkPrimary,
          ),
        ),
        subtitle: Text(
          'مشاركة بيانات تعديل الوزن فقط بدون بيانات شخصية عند التفعيل.',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10.sp,
            color: FoodScannerTokens.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _CoachTipRow extends StatelessWidget {
  final String tip;

  const _CoachTipRow({required this.tip});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.primarySoft,
        borderRadius: BorderRadius.circular(FoodScannerTokens.controlRadius),
        border: Border.all(color: FoodScannerTokens.primaryBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.tips_and_updates_outlined,
            color: FoodScannerTokens.primary,
            size: 18.sp,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              tip,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: FoodScannerTokens.inkPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
