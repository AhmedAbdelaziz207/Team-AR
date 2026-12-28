import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/verdict_and_plan_cards.dart';

/// Displays deterministic plan alignment, smart meal swap suggestion,
/// remaining daily macro budget, compensation advice, and one-tap adoption.
class PlanMatchSection extends StatelessWidget {
  final FoodScanResult result;
  final PlanMatchEvaluation evaluation;
  final TraineeDietContext? dietContext;
  final bool isAdopting;
  final ValueChanged<PlanMealSlot> onAdoptMeal;

  const PlanMatchSection({
    super.key,
    required this.result,
    required this.evaluation,
    required this.dietContext,
    required this.isAdopting,
    required this.onAdoptMeal,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _statusPalette(evaluation.status, context);
    final kcalUnit = safeTr('common.kcalShort', fallback: 'سعرة', context: context);
    final gUnit = safeTr('common.gramsUnit', fallback: 'جم', context: context);
    final slot = evaluation.bestMealSlot;
    final alreadyAdopted =
        slot != null && result.adoptedAsMealId == slot.slotId;
    final canAdopt = slot != null &&
        evaluation.detectedAllergens.isEmpty &&
        (evaluation.status == PlanMatchStatus.inPlan ||
            evaluation.status == PlanMatchStatus.smartSwap);

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: palette.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: palette.badgeBg,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(palette.icon, size: 15.sp, color: palette.accent),
                      SizedBox(width: 5.w),
                      Flexible(
                        child: Text(
                          palette.tagText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            color: palette.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (evaluation.matchScorePct > 0) ...[
                SizedBox(width: 8.w),
                Text(
                  safeTr(
                    'foodScanner.matchPct',
                    args: [evaluation.matchScorePct.toString()],
                    fallback: 'تطابق ${evaluation.matchScorePct}%',
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                    color: palette.accent,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            evaluation.headlineAr,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            evaluation.explanationAr,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5.sp,
              height: 1.4,
              color: const Color(0xFF475569),
            ),
          ),
          if (slot != null) ...[
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    safeTr(
                      'foodScanner.compareWithSlot',
                      args: [slot.labelAr, slot.calories.toStringAsFixed(0)],
                      fallback:
                          'مقارنة مع وجبة الخطة: ${slot.labelAr} (${slot.calories.toStringAsFixed(0)} $kcalUnit)',
                      context: context,
                    ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 6.h,
                    children: [
                      MacroDeltaPill(
                          label: safeTr('foodScanner.macroCal', fallback: 'سعرات', context: context),
                          delta: evaluation.calorieDelta),
                      MacroDeltaPill(
                          label: safeTr('foodScanner.macroProt', fallback: 'بروتين', context: context),
                          delta: evaluation.proteinDelta,
                          unit: gUnit),
                      MacroDeltaPill(
                          label: safeTr('foodScanner.macroCarb', fallback: 'كارب', context: context),
                          delta: evaluation.carbsDelta,
                          unit: gUnit),
                      MacroDeltaPill(
                          label: safeTr('foodScanner.macroFat', fallback: 'دهون', context: context),
                          delta: evaluation.fatsDelta,
                          unit: gUnit),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (dietContext != null && dietContext!.targetCalories > 0) ...[
            SizedBox(height: 10.h),
            RemainingBudgetBar(
              targetCalories: dietContext!.targetCalories,
              remainingAfter: evaluation.remainingCaloriesAfterMeal,
            ),
          ],
          if (evaluation.compensationAdviceAr.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.balance_rounded,
                    size: 16.sp,
                    color: const Color(0xFF1D4ED8),
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      evaluation.compensationAdviceAr,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5.sp,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (alreadyAdopted) ...[
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 12.w),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFF10B981)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF059669)),
                  SizedBox(width: 8.w),
                  Flexible(
                    child: Text(
                      safeTr(
                        'foodScanner.adoptedSuccessBanner',
                        args: [result.adoptedAsMealLabel ?? slot.labelAr],
                        fallback:
                            'تم الاعتماد في خطة اليوم (${result.adoptedAsMealLabel ?? slot.labelAr}) ✅',
                        context: context,
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF065F46),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (canAdopt) ...[
            SizedBox(height: 12.h),
            ElevatedButton.icon(
              onPressed: isAdopting ? null : () => onAdoptMeal(slot),
              icon: isAdopting
                  ? SizedBox(
                      width: 16.w,
                      height: 16.w,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      evaluation.status == PlanMatchStatus.inPlan
                          ? Icons.task_alt_rounded
                          : Icons.swap_horiz_rounded,
                    ),
              label: Text(
                evaluation.status == PlanMatchStatus.inPlan
                    ? safeTr(
                        'foodScanner.logAsSlotBtn',
                        args: [slot.labelAr],
                        fallback: 'تسجيل إنجاز «${slot.labelAr}»',
                        context: context,
                      )
                    : safeTr(
                        'foodScanner.adoptAsSwapBtn',
                        args: [slot.labelAr],
                        fallback: 'اعتماد كبديل لـ «${slot.labelAr}»',
                        context: context,
                      ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: FoodScannerTokens.primary,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 11.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static _PlanStatusPalette _statusPalette(
    PlanMatchStatus status,
    BuildContext context,
  ) =>
      switch (status) {
        PlanMatchStatus.inPlan => _PlanStatusPalette(
            tagText: safeTr(
              'foodScanner.badgeInPlanLong',
              fallback: 'ضمن خطتك الغذائية',
              context: context,
            ),
            badgeBg: const Color(0xFFEDF7F4),
            border: const Color(0xFFB7E0D5),
            accent: const Color(0xFF0D7A5F),
            icon: Icons.verified_outlined,
          ),
        PlanMatchStatus.smartSwap => _PlanStatusPalette(
            tagText: safeTr(
              'foodScanner.badgeSmartSwapLong',
              fallback: 'بديل ذكي متوافق',
              context: context,
            ),
            badgeBg: const Color(0xFFEDF7F4),
            border: const Color(0xFFB7E0D5),
            accent: const Color(0xFF0D7A5F),
            icon: Icons.swap_horiz_rounded,
          ),
        PlanMatchStatus.outOfPlan => _PlanStatusPalette(
            tagText: safeTr(
              'foodScanner.badgeOutOfPlanLong',
              fallback: 'خارج خطتك',
              context: context,
            ),
            badgeBg: const Color(0xFFFEF6EC),
            border: const Color(0xFFF6D4A6),
            accent: const Color(0xFFB45309),
            icon: Icons.warning_amber_rounded,
          ),
        PlanMatchStatus.noPlan => _PlanStatusPalette(
            tagText: safeTr(
              'foodScanner.badgeNoPlan',
              fallback: 'تقييم مستقل عن الخطة',
              context: context,
            ),
            badgeBg: const Color(0xFFF1F3F5),
            border: const Color(0xFFE5E7EB),
            accent: const Color(0xFF4B5563),
            icon: Icons.info_outline_rounded,
          ),
      };
}

class _PlanStatusPalette {
  final String tagText;
  final Color badgeBg;
  final Color border;
  final Color accent;
  final IconData icon;

  const _PlanStatusPalette({
    required this.tagText,
    required this.badgeBg,
    required this.border,
    required this.accent,
    required this.icon,
  });
}
