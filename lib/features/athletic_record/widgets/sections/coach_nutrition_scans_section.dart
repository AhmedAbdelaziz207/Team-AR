import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

/// Displays recent scanned meals, plan-compliance breakdown, allergy warnings,
/// and adopted meal swaps for both Coach and Trainee in the Athletic Record.
class CoachNutritionScansSection extends StatelessWidget {
  final List<FoodScanResult> scans;
  final bool isCoachView;

  const CoachNutritionScansSection({
    super.key,
    required this.scans,
    required this.isCoachView,
  });

  @override
  Widget build(BuildContext context) {
    final inPlan = scans
        .where((s) => s.planMatchStatus == PlanMatchStatus.inPlan)
        .length;
    final swaps = scans
        .where(
          (s) =>
              s.planMatchStatus == PlanMatchStatus.smartSwap ||
              s.adoptedAsMealId != null,
        )
        .length;
    final outOfPlan = scans
        .where(
          (s) =>
              s.planMatchStatus == PlanMatchStatus.outOfPlan &&
              s.adoptedAsMealId == null,
        )
        .length;
    final allergyCount =
        scans.where((s) => s.allergyWarnings.isNotEmpty).length;

    final visibleScans = scans.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isCoachView
              ? safeTr(
                  'record.coachScansTitleCoach',
                  fallback: 'وجبات المتدرب المصوّرة بالكاميرا (${scans.length})',
                  args: ['${scans.length}'],
                  context: context,
                )
              : safeTr(
                  'record.coachScansTitleTrainee',
                  fallback: 'أحدث الوجبات المصوّرة (${scans.length})',
                  args: ['${scans.length}'],
                  context: context,
                ),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14.5.sp,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: [
            _CountChip(
              label: safeTr(
                'record.scanChipInPlan',
                fallback: 'ضمن الخطة: $inPlan',
                args: ['$inPlan'],
                context: context,
              ),
              color: const Color(0xFF059669),
            ),
            _CountChip(
              label: safeTr(
                'record.scanChipSwap',
                fallback: 'بديل ذكي: $swaps',
                args: ['$swaps'],
                context: context,
              ),
              color: const Color(0xFF2563EB),
            ),
            _CountChip(
              label: safeTr(
                'record.scanChipOut',
                fallback: 'خارج الخطة: $outOfPlan',
                args: ['$outOfPlan'],
                context: context,
              ),
              color: const Color(0xFFDC2626),
            ),
            if (allergyCount > 0)
              _CountChip(
                label: safeTr(
                  'record.scanChipAllergy',
                  fallback: 'تنبيه حساسية: $allergyCount',
                  args: ['$allergyCount'],
                  context: context,
                ),
                color: const Color(0xFFB91C1C),
              ),
          ],
        ),
        SizedBox(height: 10.h),
        ...visibleScans.map((scan) => _ScanSummaryTile(scan: scan)),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final Color color;

  const _CountChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5.sp,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _ScanSummaryTile extends StatelessWidget {
  final FoodScanResult scan;

  const _ScanSummaryTile({required this.scan});

  String _formatWhen() {
    final dt = scan.scannedAt.toLocal();
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} • ${dt.hour}:$min';
  }

  (String, Color) _badge(BuildContext context) {
    if (scan.allergyWarnings.isNotEmpty) {
      return (
        safeTr('record.scanAllergyLabel',
            fallback: 'تحذير حساسية', context: context),
        const Color(0xFFB91C1C)
      );
    }
    if (scan.adoptedAsMealLabel != null) {
      return (
        safeTr(
          'record.scanSwapAdoptedLabel',
          fallback: 'بديل ${scan.adoptedAsMealLabel}',
          args: [scan.adoptedAsMealLabel!],
          context: context,
        ),
        const Color(0xFF059669)
      );
    }
    return switch (scan.planMatchStatus) {
      PlanMatchStatus.inPlan => (
          safeTr('foodScanner.inPlanBadge',
              fallback: 'ضمن الخطة', context: context),
          const Color(0xFF059669)
        ),
      PlanMatchStatus.smartSwap => (
          safeTr('foodScanner.smartSwapBadge',
              fallback: 'بديل ذكي', context: context),
          const Color(0xFF2563EB)
        ),
      PlanMatchStatus.outOfPlan => (
          safeTr('foodScanner.outOfPlanBadge',
              fallback: 'خارج الخطة', context: context),
          const Color(0xFFDC2626)
        ),
      PlanMatchStatus.noPlan => ('${scan.healthScore}/10', const Color(0xFF475569)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final badge = _badge(context);
    final isAr = isArabicLocale(context);
    final mealDisplayName =
        (!isAr && scan.mealNameEn.trim().isNotEmpty)
            ? scan.mealNameEn
            : scan.mealNameAr;

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(11.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mealDisplayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                Text(
                  safeTr(
                    'record.scanMetaLine',
                    fallback:
                        '${_formatWhen()} • ${scan.totalCalories.toStringAsFixed(0)} سعرة • P ${scan.proteinG.toStringAsFixed(0)}g C ${scan.carbsG.toStringAsFixed(0)}g F ${scan.fatsG.toStringAsFixed(0)}g',
                    args: [
                      _formatWhen(),
                      scan.totalCalories.toStringAsFixed(0),
                      scan.proteinG.toStringAsFixed(0),
                      scan.carbsG.toStringAsFixed(0),
                      scan.fatsG.toStringAsFixed(0),
                    ],
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.5.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: badge.$2.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              badge.$1,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.sp,
                fontWeight: FontWeight.bold,
                color: badge.$2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
