import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/macro_and_hydration_cards.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

export 'package:team_ar/features/food_scanner/widgets/cards/macro_and_hydration_cards.dart';

/// Compact Arabic RTL Light-Theme Hero Summary Card.
/// - Single unified card style (`ScannerCard`)
/// - Strict 2-accent palette (Emerald Teal + Warm Amber)
/// - Calorie RANGE shown prominently when weight is estimated
/// - Transparent confidence tier + lowest-confidence item hint (never vague "88%")
/// - Zero duplication (allergy banner & budget stay out of this card).
class ScannedMealHeaderCard extends StatelessWidget {
  final FoodScanResult result;
  final PlanMatchEvaluation? evaluation;
  final TraineeDietContext? dietContext;
  final File? imageFile;

  const ScannedMealHeaderCard({
    super.key,
    required this.result,
    this.evaluation,
    this.dietContext,
    this.imageFile,
  });

  @override
  Widget build(BuildContext context) {
    final isAr = isArabicLocale(context);
    final primaryTitle = (!isAr && result.mealNameEn.isNotEmpty)
        ? result.mealNameEn
        : result.mealNameAr;

    final tier = result.overallConfidenceTier;
    final confColor = switch (tier) {
      IngredientConfidenceTier.high => FoodScannerTokens.primary,
      IngredientConfidenceTier.medium => FoodScannerTokens.accentAlt,
      IngredientConfidenceTier.low => FoodScannerTokens.accentAlt,
    };
    final confBg = switch (tier) {
      IngredientConfidenceTier.high => FoodScannerTokens.primarySoft,
      IngredientConfidenceTier.medium => FoodScannerTokens.accentAltSoft,
      IngredientConfidenceTier.low => FoodScannerTokens.accentAltSoft,
    };

    return ScannerCard(
      padding: EdgeInsets.all(14.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (imageFile != null) ...[
                ClipRRect(
                  borderRadius:
                      BorderRadius.circular(FoodScannerTokens.controlRadius),
                  child: Image.file(
                    imageFile!,
                    width: 48.w,
                    height: 48.w,
                    fit: BoxFit.cover,
                    cacheWidth: 160,
                  ),
                ),
                SizedBox(width: 12.w),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15.5.sp,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        color: FoodScannerTokens.inkPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: confBg,
                        borderRadius: BorderRadius.circular(
                          FoodScannerTokens.chipRadius,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            tier == IngredientConfidenceTier.high
                                ? Icons.verified_outlined
                                : Icons.info_outline_rounded,
                            size: 13.sp,
                            color: confColor,
                          ),
                          SizedBox(width: 4.w),
                          Flexible(
                            child: Text(
                              result.confidenceSummaryAr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w700,
                                color: confColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (result.isWaterOrDrink && result.effectiveHydrationMl > 0) ...[
            SizedBox(height: 12.h),
            HydrationHeroBox(result: result, dietContext: dietContext),
          ],
          if (!result.isPureWater) ...[
            SizedBox(height: 12.h),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8.w,
              runSpacing: 6.h,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.hasCalorieRange
                          ? result.calorieRangeLabelAr
                          : NutritionFormat.kcal(result.totalCalories),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 22.sp,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        color: FoodScannerTokens.accentAlt,
                      ),
                    ),
                    if (result.hasCalorieRange)
                      Text(
                        'المتوسط ${NutritionFormat.kcal(result.totalCalories)}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: FoodScannerTokens.inkMuted,
                        ),
                      ),
                  ],
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: FoodScannerTokens.surfaceSubtle,
                    borderRadius:
                        BorderRadius.circular(FoodScannerTokens.chipRadius),
                  ),
                  child: Text(
                    'الوزن: ${result.approxWeightRangeAr}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: FoodScannerTokens.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: HeroMacroBox(
                    label: 'بروتين',
                    value: NutritionFormat.grams(result.proteinG),
                    subLabel: '${result.proteinDensityPct.round()}% طاقة',
                    accent: FoodScannerTokens.primary,
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: HeroMacroBox(
                    label: 'كارب',
                    value: NutritionFormat.grams(result.carbsG),
                    subLabel: result.fiberG > 0
                        ? 'ألياف ${NutritionFormat.grams(result.fiberG)}'
                        : '',
                    accent: FoodScannerTokens.accentAlt,
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: HeroMacroBox(
                    label: 'دهون',
                    value: NutritionFormat.grams(result.fatsG),
                    subLabel: result.saturatedFatG > 0
                        ? 'مشبعة ${NutritionFormat.grams(result.saturatedFatG)}'
                        : '',
                    accent: FoodScannerTokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
