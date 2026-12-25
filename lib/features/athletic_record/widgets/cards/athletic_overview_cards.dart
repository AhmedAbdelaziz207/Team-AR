import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/coach_record_note_model.dart';
import 'package:team_ar/features/athletic_record/widgets/charts/athletic_charts.dart';

class AthleticHeroScoreCard extends StatelessWidget {
  final AthleticRecordSummary summary;
  final bool isCoachView;

  const AthleticHeroScoreCard({
    super.key,
    required this.summary,
    required this.isCoachView,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF102E50), Color(0xFF1E3A5F)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF102E50).withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          AthleticScoreRing(score: summary.athleticScore),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary.scoreGradeLabelAr,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15.5.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  safeTr(
                    'record.disciplineScoreTitle',
                    fallback: 'مؤشر الانضباط الرياضي (${summary.traineeName})',
                    args: [summary.traineeName],
                    context: context,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    color: Colors.white70,
                  ),
                ),
                SizedBox(height: 8.h),
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: [
                    _HeroPill(
                      text: safeTr(
                        'record.prsPill',
                        fallback: '🏆 ${summary.totalPersonalRecords} أرقام',
                        args: ['${summary.totalPersonalRecords}'],
                        context: context,
                      ),
                    ),
                    _HeroPill(
                      text: safeTr(
                        'record.dietPill',
                        fallback:
                            '🥗 ${summary.mealCompliancePct.toStringAsFixed(0)}% تغذية',
                        args: [summary.mealCompliancePct.toStringAsFixed(0)],
                        context: context,
                      ),
                    ),
                    if (!isCoachView && summary.todayScannedCalories > 0)
                      _HeroPill(
                        text: safeTr(
                          'record.scannedCalPill',
                          fallback:
                              '📸 ${summary.todayScannedCalories.toStringAsFixed(0)} سعرة اليوم',
                          args: [summary.todayScannedCalories.toStringAsFixed(0)],
                          context: context,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final String text;
  const _HeroPill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5.sp,
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class LatestCoachNoteCard extends StatelessWidget {
  final CoachRecordNoteModel note;
  final bool canDelete;
  final VoidCallback onDelete;

  const LatestCoachNoteCard({
    super.key,
    required this.note,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(note.categoryEmoji, style: TextStyle(fontSize: 22.sp)),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  safeTr(
                    'record.coachNoteHeader',
                    fallback: 'توجيه الكابتن • ${note.categoryLabelAr}',
                    args: [note.categoryLabelAr],
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF92400E),
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  note.note,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.sp,
                    color: const Color(0xFF451A03),
                  ),
                ),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              color: const Color(0xFF92400E),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

class AthleticKpiTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;

  const AthleticKpiTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(13.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9.r),
                ),
                child: Icon(icon, size: 16.sp, color: iconColor),
              ),
              SizedBox(width: 7.w),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 16.5.sp,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF0F172A),
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }
}

class ActivityHeatmapCard extends StatelessWidget {
  final Map<String, int> heatmapCounts;

  const ActivityHeatmapCard({super.key, required this.heatmapCounts});

  Color _cellColor(int level) {
    switch (level) {
      case 1:
        return const Color(0xFFA7F3D0);
      case 2:
        return const Color(0xFF34D399);
      case 3:
        return const Color(0xFF059669);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = heatmapCounts.keys.toList();
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  safeTr(
                    'record.heatmapTitle',
                    fallback: 'خريطة الالتزام (آخر 28 يوماً)',
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              Text(
                safeTr(
                  'record.heatmapLegend',
                  fallback: 'تمرين / قياس',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5.sp,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: keys.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6.h,
              crossAxisSpacing: 6.w,
              childAspectRatio: 1.35,
            ),
            itemBuilder: (context, index) {
              final k = keys[index];
              final level = heatmapCounts[k] ?? 0;
              return Tooltip(
                message: k,
                child: Container(
                  decoration: BoxDecoration(
                    color: _cellColor(level),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class AthleticInsightCard extends StatelessWidget {
  final AthleticInsight insight;

  const AthleticInsightCard({super.key, required this.insight});

  (Color, Color, IconData) _palette() {
    switch (insight.severity) {
      case InsightSeverity.alert:
        return (const Color(0xFFFEF2F2), const Color(0xFFDC2626), Icons.error_outline_rounded);
      case InsightSeverity.warning:
        return (const Color(0xFFFFFBEB), const Color(0xFFD97706), Icons.tips_and_updates_rounded);
      case InsightSeverity.positive:
        return (const Color(0xFFECFDF5), const Color(0xFF059669), Icons.trending_up_rounded);
      case InsightSeverity.info:
        return (const Color(0xFFEFF6FF), const Color(0xFF2563EB), Icons.insights_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _palette();
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: style.$1,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: style.$2.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(style.$3, color: style.$2, size: 20.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: style.$2),
                ),
                SizedBox(height: 2.h),
                Text(
                  insight.body,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp, color: const Color(0xFF1E293B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
