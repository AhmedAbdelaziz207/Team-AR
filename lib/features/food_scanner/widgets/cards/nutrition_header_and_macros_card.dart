import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/macro_and_hydration_cards.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

export 'package:team_ar/features/food_scanner/widgets/cards/macro_and_hydration_cards.dart';

/// Hero Decision Card displaying instant verdict, trust/provenance badge,
/// calories + % of daily goal, P/C/F with protein density, hydration gain,
/// and after-meal remaining daily budget in < 2 seconds.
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
    final primaryTitle =
        (!isAr && result.mealNameEn.isNotEmpty) ? result.mealNameEn : result.mealNameAr;
    final hasTarget = (dietContext?.targetCalories ?? 0) > 0;
    final calSharePct = hasTarget
        ? ((result.totalCalories / dietContext!.targetCalories) * 100).round()
        : 0;
    final (String sourceLabel, IconData sourceIcon, Color sourceColor) =
        _sourceBadge(result);
    final (String verdictLabel, Color verdictColor) =
        _instantVerdict(result, evaluation);

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [FoodScannerTokens.navyDark, FoodScannerTokens.navyMid],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: verdictColor.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (imageFile != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: Image.file(
                    imageFile!,
                    width: 56.w,
                    height: 56.w,
                    fit: BoxFit.cover,
                    cacheWidth: 180,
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
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 4.h,
                      children: [
                        _MiniPill(icon: sourceIcon, label: sourceLabel, color: sourceColor),
                        _MiniPill(
                          icon: Icons.verified_rounded,
                          label: verdictLabel,
                          color: verdictColor,
                        ),
                      ],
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
            SizedBox(height: 14.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Icon(Icons.local_fire_department_rounded, color: Colors.amber, size: 26),
                SizedBox(width: 6.w),
                Text(
                  result.totalCalories.toStringAsFixed(0),
                  style: TextStyle(
                    fontSize: 30.sp,
                    height: 1.0,
                    fontWeight: FontWeight.w900,
                    color: Colors.amber,
                  ),
                ),
                SizedBox(width: 6.w),
                Padding(
                  padding: EdgeInsets.only(bottom: 4.h),
                  child: Text(
                    hasTarget
                        ? '${safeTr('common.kcalShort', fallback: 'سعرة', context: context)} • $calSharePct% من يومك'
                        : safeTr('common.kcalUnit', fallback: 'سعرة حرارية', context: context),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Text(
                    result.approxWeightRangeAr,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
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
                    label: safeTr('foodScanner.protein', fallback: 'بروتين', context: context),
                    value: '${result.proteinG.toStringAsFixed(1)}g',
                    subLabel: result.proteinDensityPct >= 22
                        ? 'كثافة ${result.proteinDensityPct.round()}% 💪'
                        : '${result.proteinDensityPct.round()}% طاقة',
                    accent: const Color(0xFF60A5FA),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: HeroMacroBox(
                    label: safeTr('foodScanner.carbs', fallback: 'كارب', context: context),
                    value: '${result.carbsG.toStringAsFixed(1)}g',
                    subLabel: result.sugarG >= 12
                        ? 'سكر ${result.sugarG.toStringAsFixed(0)}g'
                        : 'ألياف ${result.fiberG.toStringAsFixed(0)}g',
                    accent: Colors.amber,
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: HeroMacroBox(
                    label: safeTr('foodScanner.fats', fallback: 'دهون', context: context),
                    value: '${result.fatsG.toStringAsFixed(1)}g',
                    subLabel: 'مشبعة ${result.saturatedFatG.toStringAsFixed(0)}g',
                    accent: const Color(0xFFF87171),
                  ),
                ),
              ],
            ),
            if (evaluation != null && hasTarget) ...[
              SizedBox(height: 10.h),
              AfterMealRemainingStrip(evaluation: evaluation!),
            ],
          ],
        ],
      ),
    );
  }

  static (String, IconData, Color) _sourceBadge(FoodScanResult r) =>
      switch (r.sourceType) {
        ScanSourceType.barcode => ('باركود موثّق 100%', Icons.qr_code_2_rounded, const Color(0xFF34D399)),
        ScanSourceType.verifiedDb => ('قاعدة موثّقة 98%', Icons.verified_outlined, const Color(0xFF34D399)),
        ScanSourceType.waterQuick => ('تسجيل فوري 100%', Icons.water_drop_rounded, const Color(0xFF38BDF8)),
        ScanSourceType.repeatMeal => ('وجبة متكررة ⚡', Icons.replay_rounded, const Color(0xFF60A5FA)),
        ScanSourceType.cacheHit => ('تحليل فوري ${r.confidenceScore}%', Icons.bolt_rounded, Colors.amber),
        ScanSourceType.aiLabel => ('قراءة ملصق ${r.confidenceScore}%', Icons.document_scanner_rounded, const Color(0xFF38BDF8)),
        ScanSourceType.aiWater => ('تحليل مشروب ${r.confidenceScore}%', Icons.local_drink_rounded, const Color(0xFF38BDF8)),
        ScanSourceType.aiPlate => ('تحليل ذكي ${r.confidenceScore}%', Icons.auto_awesome_rounded, Colors.amber),
      };

  static (String, Color) _instantVerdict(FoodScanResult r, PlanMatchEvaluation? eval) {
    if (r.allergyWarnings.isNotEmpty || (eval?.detectedAllergens.isNotEmpty ?? false)) {
      return ('تحذير حساسية!', const Color(0xFFF87171));
    }
    if (eval?.status == PlanMatchStatus.inPlan) return ('ضمن خطتك', const Color(0xFF34D399));
    if (eval?.status == PlanMatchStatus.smartSwap) return ('بديل ذكي', const Color(0xFF60A5FA));
    return switch (r.healthVerdict) {
      HealthVerdict.ideal => ('ممتازة ${r.healthScore}/10', const Color(0xFF34D399)),
      HealthVerdict.moderate => ('متوازنة ${r.healthScore}/10', Colors.amber),
      HealthVerdict.caution => ('راقب الحصة ${r.healthScore}/10', const Color(0xFFFB923C)),
      HealthVerdict.avoid => ('تجنبها ${r.healthScore}/10', const Color(0xFFF87171)),
    };
  }
}

class _MiniPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MiniPill({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.sp,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
