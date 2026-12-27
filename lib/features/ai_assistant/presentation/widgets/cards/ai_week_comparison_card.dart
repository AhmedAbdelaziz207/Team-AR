import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_evidence_badge_row.dart';

/// Feature 10: Week-over-week comparison card showing raw SQL numbers alongside insight.
class AiWeekComparisonCard extends StatelessWidget {
  final AiWeekComparisonData data;
  const AiWeekComparisonCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'مقارنة بالأسبوع الماضي',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 8.h),
          if (!data.hasEnoughData)
            Text(
              data.message.isNotEmpty
                  ? data.message
                  : 'مش كفاية بيانات للمقارنة حالياً.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                color: const Color(0xFF64748B),
              ),
            )
          else ...[
            _CompareRow(
              label: 'أيام التمرين',
              current: data.currentWorkouts,
              previous: data.previousWorkouts,
            ),
            SizedBox(height: 8.h),
            _CompareRow(
              label: 'الوجبات المسجلة',
              current: data.currentMeals,
              previous: data.previousMeals,
            ),
          ],
          SizedBox(height: 8.h),
          Text(
            data.insightLine,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryColor,
            ),
          ),
          if (data.evidence != null) ...[
            SizedBox(height: 8.h),
            AiEvidenceBadgeRow(evidence: data.evidence!),
          ],
        ],
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  final String label;
  final int current;
  final int previous;

  const _CompareRow({
    required this.label,
    required this.current,
    required this.previous,
  });

  @override
  Widget build(BuildContext context) {
    final maxVal = (current > previous ? current : previous).clamp(1, 100);
    final diff = current - previous;
    final diffLabel = diff > 0 ? '+$diff' : '$diff';
    final diffColor = diff > 0
        ? const Color(0xFF059669)
        : diff < 0
            ? const Color(0xFFDC2626)
            : const Color(0xFF64748B);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
              ),
            ),
            Text(
              '$current مقابل $previous ($diffLabel)',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                fontWeight: FontWeight.bold,
                color: diffColor,
              ),
            ),
          ],
        ),
        SizedBox(height: 4.h),
        LinearProgressIndicator(
          value: current / maxVal,
          minHeight: 6.h,
          borderRadius: BorderRadius.circular(8.r),
          backgroundColor: const Color(0xFFE2E8F0),
          color: AppColors.newPrimaryColor,
        ),
      ],
    );
  }
}
