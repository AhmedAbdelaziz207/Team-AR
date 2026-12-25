import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/widgets/cards/athletic_overview_cards.dart';
import 'package:team_ar/features/athletic_record/widgets/sections/coach_nutrition_scans_section.dart';

/// Overview tab composing Athletic Score hero, pinned coach note, 2x2 KPIs,
/// 28-day activity heatmap, and actionable insights.
class OverviewTabSection extends StatelessWidget {
  final AthleticRecordSummary summary;
  final bool isCoachView;
  final VoidCallback onQuickCheckinTap;
  final ValueChanged<String> onDeleteCoachNote;

  const OverviewTabSection({
    super.key,
    required this.summary,
    required this.isCoachView,
    required this.onQuickCheckinTap,
    required this.onDeleteCoachNote,
  });

  @override
  Widget build(BuildContext context) {
    final visibleInsights = isCoachView
        ? summary.insights
        : summary.insights.where((i) => !i.forCoachOnly).toList();

    final String monthlyVolText = summary.monthlyVolumeKg >= 1000
        ? '${(summary.monthlyVolumeKg / 1000).toStringAsFixed(1)} ${safeTr('common.tonUnit', fallback: 'طن', context: context)}'
        : '${summary.monthlyVolumeKg.toStringAsFixed(0)} ${safeTr('common.kgUnit', fallback: 'كجم', context: context)}';

    final String weightText = summary.latestWeightKg != null
        ? '${summary.latestWeightKg!.toStringAsFixed(1)} ${safeTr('common.kgUnit', fallback: 'كجم', context: context)}'
        : safeTr('record.notLogged', fallback: 'لم يُسجّل', context: context);

    final signedDelta = summary.weightDeltaKg != null
        ? '${summary.weightDeltaKg! > 0 ? '+' : ''}${summary.weightDeltaKg!.toStringAsFixed(1)}'
        : '';
    final String weightSub = summary.weightDeltaKg != null
        ? safeTr(
            'record.weightDeltaAcross',
            fallback: '$signedDelta كجم عبر السجل',
            args: [signedDelta],
            context: context,
          )
        : (summary.bmi != null
            ? 'BMI ${summary.bmi!.toStringAsFixed(1)}'
            : safeTr('record.logWeightSub',
                fallback: 'سجّل وزنك للمتابعة', context: context));

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 90.h),
      children: [
        AthleticHeroScoreCard(summary: summary, isCoachView: isCoachView),
        if (summary.coachNotes.isNotEmpty) ...[
          SizedBox(height: 12.h),
          LatestCoachNoteCard(
            note: summary.coachNotes.first,
            canDelete: isCoachView,
            onDelete: () => onDeleteCoachNote(summary.coachNotes.first.id),
          ),
        ],
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: AthleticKpiTile(
                icon: Icons.local_fire_department_rounded,
                iconColor: const Color(0xFFF97316),
                title: safeTr('record.streakCardTitle',
                    fallback: 'سلسلة الالتزام', context: context),
                value: safeTr(
                  'record.daysCount',
                  fallback: '${summary.currentStreakDays} يوم',
                  args: ['${summary.currentStreakDays}'],
                  context: context,
                ),
                subtitle: safeTr(
                  'record.longestStreakSub',
                  fallback: 'أطول سلسلة: ${summary.longestStreakDays} يوم',
                  args: ['${summary.longestStreakDays}'],
                  context: context,
                ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: AthleticKpiTile(
                icon: Icons.fitness_center_rounded,
                iconColor: AppColors.newPrimaryColor,
                title: safeTr('record.weeklyActivityTitle',
                    fallback: 'نشاط الأسبوع', context: context),
                value:
                    '${summary.workoutsLast7Days} ${safeTr('common.daysLabel', fallback: 'أيام', context: context)}',
                subtitle: safeTr(
                  'record.totalWorkoutsSub',
                  fallback: 'الإجمالي: ${summary.totalWorkoutsLogged} تمرين',
                  args: ['${summary.totalWorkoutsLogged}'],
                  context: context,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        Row(
          children: [
            Expanded(
              child: AthleticKpiTile(
                icon: Icons.bar_chart_rounded,
                iconColor: const Color(0xFF102E50),
                title: safeTr('record.monthlyVolumeTitle',
                    fallback: 'الحمل الشهري', context: context),
                value: monthlyVolText,
                subtitle: summary.volumeTrendPct != null
                    ? '${summary.volumeTrendPct! >= 0 ? '▲' : '▼'} ${safeTr('record.vsPrevTrend', fallback: '${summary.volumeTrendPct!.abs().toStringAsFixed(0)}% عن السابق', args: [summary.volumeTrendPct!.abs().toStringAsFixed(0)], context: context)}'
                    : safeTr(
                        'record.prsCountSub',
                        fallback: '${summary.totalPersonalRecords} تمارين بأرقام',
                        args: ['${summary.totalPersonalRecords}'],
                        context: context,
                      ),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: AthleticKpiTile(
                icon: Icons.monitor_weight_rounded,
                iconColor: const Color(0xFF10B981),
                title: safeTr('record.weightBodyTitle',
                    fallback: 'الوزن والجسم', context: context),
                value: weightText,
                subtitle: weightSub,
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),
        ActivityHeatmapCard(heatmapCounts: summary.heatmapCounts),
        if (summary.recentFoodScans.isNotEmpty) ...[
          SizedBox(height: 14.h),
          CoachNutritionScansSection(
            scans: summary.recentFoodScans,
            isCoachView: isCoachView,
          ),
        ],
        if (visibleInsights.isNotEmpty) ...[
          SizedBox(height: 14.h),
          Text(
            safeTr('record.smartInsightsTitle',
                fallback: 'تحليلات ذكية للأداء', context: context),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14.5.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 8.h),
          ...visibleInsights.map((i) => AthleticInsightCard(insight: i)),
        ],
        if (!isCoachView) ...[
          SizedBox(height: 12.h),
          ElevatedButton.icon(
            onPressed: onQuickCheckinTap,
            icon: const Icon(Icons.add_chart_rounded),
            label: Text(
              safeTr(
                'record.logTodayFullBtn',
                fallback: 'تسجيل قياسات اليوم (وزن • نوم • مياه • حالة ألم)',
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF102E50),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 13.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
