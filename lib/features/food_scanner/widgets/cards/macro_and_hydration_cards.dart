import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Hydration banner shown inside Hero Card for water & beverage scans.
class HydrationHeroBox extends StatelessWidget {
  final FoodScanResult result;
  final TraineeDietContext? dietContext;

  const HydrationHeroBox({super.key, required this.result, this.dietContext});

  @override
  Widget build(BuildContext context) {
    final effectiveMl = result.effectiveHydrationMl.round();
    final pct = dietContext != null && dietContext!.waterTargetMl > 0
        ? ((dietContext!.consumedWaterMlToday / dietContext!.waterTargetMl) * 100)
            .round()
            .clamp(0, 100)
        : 0;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.water.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.water_drop_rounded, color: Color(0xFF38BDF8), size: 28),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '+$effectiveMl مل ترطيب فعلي 💧',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  result.containerLabelAr.isNotEmpty
                      ? '${result.containerLabelAr}${pct > 0 ? ' • إنجاز المياه اليوم $pct%' : ''}'
                      : 'تمت الإضافة تلقائياً لعدّاد المياه اليومي${pct > 0 ? ' ($pct%)' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.5.sp,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Highlighted macro tile inside the dark Hero Card.
class HeroMacroBox extends StatelessWidget {
  final String label;
  final String value;
  final String subLabel;
  final Color accent;

  const HeroMacroBox({
    super.key,
    required this.label,
    required this.value,
    required this.subLabel,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16.sp,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              subLabel,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 9.5.sp,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Remaining daily budget summary strip shown directly inside the Hero Card.
class AfterMealRemainingStrip extends StatelessWidget {
  final PlanMatchEvaluation evaluation;

  const AfterMealRemainingStrip({super.key, required this.evaluation});

  @override
  Widget build(BuildContext context) {
    final isOver = evaluation.remainingCaloriesAfterMeal < 0;
    final remCal = evaluation.remainingCaloriesAfterMeal;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: (isOver ? FoodScannerTokens.danger : FoodScannerTokens.success)
            .withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Text(
        isOver
            ? '⚠️ تجاوزت هدف اليوم بـ ${(-remCal).round()} سعرة • متبقي بروتين ${evaluation.remainingProteinAfterMeal.clamp(0, 999).round()}g'
            : 'المتبقي لك اليوم: ${remCal.round()} سعرة • P ${evaluation.remainingProteinAfterMeal.clamp(0, 999).round()}g • C ${evaluation.remainingCarbsAfterMeal.clamp(0, 999).round()}g • F ${evaluation.remainingFatsAfterMeal.clamp(0, 999).round()}g',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5.sp,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Secondary micro-nutrients row shown inside the "Details" tab.
class ExtendedMacrosGrid extends StatelessWidget {
  final FoodScanResult result;

  const ExtendedMacrosGrid({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final gUnit = safeTr('common.gramsUnit', fallback: 'جم', context: context);
    return Row(
      children: [
        Expanded(
          child: _MicroTile(
            label: safeTr('foodScanner.saturatedFat', fallback: 'دهون مشبعة', context: context),
            valueText: '${result.saturatedFatG.toStringAsFixed(1)} $gUnit',
            color: const Color(0xFFB91C1C),
            icon: Icons.opacity_rounded,
          ),
        ),
        SizedBox(width: 6.w),
        Expanded(
          child: _MicroTile(
            label: safeTr('foodScanner.fiber', fallback: 'ألياف', context: context),
            valueText: '${result.fiberG.toStringAsFixed(1)} $gUnit',
            color: FoodScannerTokens.fiber,
            icon: Icons.eco_rounded,
          ),
        ),
        SizedBox(width: 6.w),
        Expanded(
          child: _MicroTile(
            label: safeTr('foodScanner.sugar', fallback: 'سكريات', context: context),
            valueText: '${result.sugarG.toStringAsFixed(1)} $gUnit',
            color: FoodScannerTokens.sugar,
            icon: Icons.cookie_outlined,
          ),
        ),
        SizedBox(width: 6.w),
        Expanded(
          child: _MicroTile(
            label: safeTr('foodScanner.sodium', fallback: 'صوديوم', context: context),
            valueText: '${result.sodiumMg.toStringAsFixed(0)} mg',
            color: FoodScannerTokens.water,
            icon: Icons.science_outlined,
          ),
        ),
      ],
    );
  }
}

class _MicroTile extends StatelessWidget {
  final String label;
  final String valueText;
  final Color color;
  final IconData icon;

  const _MicroTile({
    required this.label,
    required this.valueText,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 16.sp),
          SizedBox(height: 3.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              valueText,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w800,
                color: FoodScannerTokens.inkPrimary,
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 9.5.sp,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
