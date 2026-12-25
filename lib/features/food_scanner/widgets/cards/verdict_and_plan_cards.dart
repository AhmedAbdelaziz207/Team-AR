import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

class AllergyDangerBanner extends StatelessWidget {
  final List<String> allergens;

  const AllergyDangerBanner({super.key, required this.allergens});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFDC2626),
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.gpp_maybe_rounded, color: Colors.white),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  safeTr(
                    'foodScanner.allergyBannerTitle',
                    fallback: 'تنبيه حساسية فوري من ملفك الصحي',
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                ...allergens.map(
                  (a) => Text(
                    '• $a',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      color: Colors.white,
                    ),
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

class QualityBadge extends StatelessWidget {
  final String label;
  final Color color;

  const QualityBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10.r),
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

class VerdictBulletGroup extends StatelessWidget {
  final String title;
  final List<String> items;
  final IconData icon;
  final Color color;

  const VerdictBulletGroup({
    super.key,
    required this.title,
    required this.items,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5.sp,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 3.h),
        ...items.map(
          (line) => Padding(
            padding: EdgeInsets.only(bottom: 2.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 14.sp, color: color),
                SizedBox(width: 5.w),
                Expanded(
                  child: Text(
                    line,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class MacroDeltaPill extends StatelessWidget {
  final String label;
  final double delta;
  final String unit;

  const MacroDeltaPill({
    super.key,
    required this.label,
    required this.delta,
    this.unit = '',
  });

  @override
  Widget build(BuildContext context) {
    final prefix = delta > 0 ? '+' : '';
    final isClose = delta.abs() <= 10;
    final color = isClose
        ? const Color(0xFF059669)
        : delta > 0
            ? const Color(0xFFD97706)
            : const Color(0xFF2563EB);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        '$label: $prefix${delta.toStringAsFixed(0)}${unit.isEmpty ? '' : ' $unit'}',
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

class RemainingBudgetBar extends StatelessWidget {
  final double targetCalories;
  final double remainingAfter;

  const RemainingBudgetBar({
    super.key,
    required this.targetCalories,
    required this.remainingAfter,
  });

  @override
  Widget build(BuildContext context) {
    final consumedRatio =
        ((targetCalories - remainingAfter) / targetCalories).clamp(0.0, 1.0);
    final isOver = remainingAfter < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                safeTr(
                  'foodScanner.remainingAfterMeal',
                  fallback: 'المتبقي من سعرات اليوم بعد هذه الوجبة:',
                  context: context,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.sp,
                  color: const Color(0xFF475569),
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Text(
              isOver
                  ? safeTr(
                      'foodScanner.overByCal',
                      args: [(-remainingAfter).toStringAsFixed(0)],
                      fallback: 'تجاوز ${(-remainingAfter).toStringAsFixed(0)} سعرة',
                      context: context,
                    )
                  : '${remainingAfter.toStringAsFixed(0)} ${safeTr('common.kcalShort', fallback: 'سعرة', context: context)}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                fontWeight: FontWeight.bold,
                color:
                    isOver ? const Color(0xFFDC2626) : const Color(0xFF059669),
              ),
            ),
          ],
        ),
        SizedBox(height: 5.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(6.r),
          child: LinearProgressIndicator(
            value: consumedRatio,
            minHeight: 7.h,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: AlwaysStoppedAnimation<Color>(
              isOver ? const Color(0xFFDC2626) : const Color(0xFF10B981),
            ),
          ),
        ),
      ],
    );
  }
}
