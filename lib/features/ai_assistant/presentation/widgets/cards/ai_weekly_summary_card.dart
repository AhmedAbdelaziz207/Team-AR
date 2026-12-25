import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_plus/share_plus.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';

/// Feature 9: Stored weekly summary snapshot card with share support (`share_plus`).
class AiWeeklySummaryCard extends StatelessWidget {
  final AiWeeklySummaryData summary;
  const AiWeeklySummaryCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF102E50), Color(0xFF1E4068)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'الملخص الأسبوعي (${summary.weekStart})',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'مشاركة الملخص',
                icon: const Icon(Icons.share_rounded, color: Colors.amber, size: 20),
                onPressed: () {
                  Share.share(
                    'ملخص Team-AR الأسبوعي (${summary.weekStart})\n${summary.summaryText}',
                  );
                },
              ),
            ],
          ),
          Text(
            summary.summaryText,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              _PillStat(
                label: 'الالتزام',
                value: '${summary.avgAdherencePct}%',
                color: Colors.amber,
              ),
              _PillStat(
                label: 'متقدمون',
                value: '${summary.progressed.length}',
                color: const Color(0xFF34D399),
              ),
              _PillStat(
                label: 'متابعة مطلوبة',
                value: '${summary.stalled.length}',
                color: AppColors.newPrimaryColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PillStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _PillStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Text(
        '$label: $value',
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
