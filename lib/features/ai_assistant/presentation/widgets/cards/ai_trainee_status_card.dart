import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_evidence_badge_row.dart';

/// Feature 7: Trainee status card with SQL-computed adherence & explicit formula.
class AiTraineeStatusCard extends StatelessWidget {
  final AiTraineeStatusData data;
  const AiTraineeStatusCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final pctColor = data.adherencePct >= 75
        ? const Color(0xFF059669)
        : data.adherencePct >= 50
            ? const Color(0xFFD97706)
            : const Color(0xFFDC2626);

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
          Row(
            children: [
              Expanded(
                child: Text(
                  data.traineeName,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.black,
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: pctColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Text(
                  data.levelLabel,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.5.sp,
                    fontWeight: FontWeight.bold,
                    color: pctColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Text(
                '${data.adherencePct}%',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w900,
                  color: pctColor,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      value: (data.adherencePct / 100).clamp(0.0, 1.0),
                      minHeight: 7.h,
                      borderRadius: BorderRadius.circular(8.r),
                      backgroundColor: const Color(0xFFE2E8F0),
                      color: pctColor,
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '${data.completedWorkouts} من ${data.plannedWorkouts} تمرين • ${data.periodLabel}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5.sp,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            'محتاج تركيز في: ${data.focusArea}',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            data.definitionNote,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 9.5.sp,
              color: const Color(0xFF64748B),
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
