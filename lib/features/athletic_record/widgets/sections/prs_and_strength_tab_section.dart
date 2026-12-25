import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/widgets/charts/athletic_charts.dart';

/// Displays weekly training volume bars, selected exercise weight progression curve,
/// and Personal Records (PR) Hall of Fame.
class PrsAndStrengthTabSection extends StatelessWidget {
  final AthleticRecordSummary summary;
  final String? selectedExerciseName;
  final ValueChanged<String> onSelectExercise;

  const PrsAndStrengthTabSection({
    super.key,
    required this.summary,
    required this.selectedExerciseName,
    required this.onSelectExercise,
  });

  @override
  Widget build(BuildContext context) {
    ExercisePersonalRecord? activePr;
    if (summary.personalRecords.isNotEmpty) {
      activePr = summary.personalRecords.firstWhere(
        (p) => p.exerciseName == selectedExerciseName,
        orElse: () => summary.personalRecords.first,
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 90.h),
      children: [
        _SectionCard(
          title: safeTr(
            'record.weeklyVolumeChartTitle',
            fallback: 'الحجم التدريبي الأسبوعي (Volume)',
            context: context,
          ),
          trailing: summary.volumeTrendPct != null
              ? _TrendPill(pct: summary.volumeTrendPct!)
              : null,
          child: WeeklyVolumeBarChart(weeks: summary.weeklyVolumes),
        ),
        SizedBox(height: 14.h),
        if (summary.personalRecords.isEmpty)
          const _EmptyStrengthCard()
        else ...[
          _SectionCard(
            title: safeTr(
              'record.strengthCurveChartTitle',
              fallback: 'منحنى تطوّر الأوزان حسب التمرين',
              context: context,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 36.h,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: summary.personalRecords.length,
                    separatorBuilder: (_, __) => SizedBox(width: 8.w),
                    itemBuilder: (context, index) {
                      final pr = summary.personalRecords[index];
                      final isSelected =
                          activePr?.exerciseName == pr.exerciseName;
                      return ChoiceChip(
                        label: Text(
                          pr.exerciseName,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF334155),
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: AppColors.newPrimaryColor,
                        backgroundColor: const Color(0xFFF1F5F9),
                        onSelected: (_) => onSelectExercise(pr.exerciseName),
                      );
                    },
                  ),
                ),
                SizedBox(height: 12.h),
                if (activePr != null) ...[
                  TrendLineChart(
                    values: activePr.progressionPoints
                        .map((e) => e.maxWeightKg)
                        .toList(),
                    labels: activePr.progressionPoints
                        .map((e) => '${e.date.day}/${e.date.month}')
                        .toList(),
                    lineColor: const Color(0xFF102E50),
                    unitSuffix: safeTr('common.kgUnit',
                        fallback: 'كجم', context: context),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          safeTr(
                            'record.topWeightLine',
                            fallback:
                                'أعلى وزن: ${activePr.maxWeightKg.toStringAsFixed(1)} كجم × ${activePr.bestRepsAtMaxWeight}',
                            args: [
                              activePr.maxWeightKg.toStringAsFixed(1),
                              '${activePr.bestRepsAtMaxWeight}',
                            ],
                            context: context,
                          ),
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          safeTr(
                            'record.est1RmLine',
                            fallback:
                                '1RM تقديري: ${activePr.estimated1RmKg.toStringAsFixed(1)} كجم',
                            args: [activePr.estimated1RmKg.toStringAsFixed(1)],
                            context: context,
                          ),
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.bold,
                            color: AppColors.newPrimaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            safeTr(
              'record.prHallOfFame',
              fallback: 'لوحة الأرقام القياسية (PR Hall of Fame)',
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
          ...summary.personalRecords.map((pr) => _PrCard(pr: pr)),
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;

  const _SectionCard({
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          SizedBox(height: 10.h),
          child,
        ],
      ),
    );
  }
}

class _TrendPill extends StatelessWidget {
  final double pct;
  const _TrendPill({required this.pct});

  @override
  Widget build(BuildContext context) {
    final up = pct >= 0;
    final color = up ? const Color(0xFF059669) : const Color(0xFFD97706);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Text(
        '${up ? '+' : ''}${pct.toStringAsFixed(0)}%',
        style: TextStyle(
          fontSize: 11.sp,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _PrCard extends StatelessWidget {
  final ExercisePersonalRecord pr;

  const _PrCard({required this.pr});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(13.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.emoji_events_rounded,
              color: Colors.amber[800],
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pr.exerciseName,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                Text(
                  safeTr(
                    'record.prSessionsDateLine',
                    fallback:
                        '${pr.totalSessions} جلسات • ${pr.achievedAt.day}/${pr.achievedAt.month}/${pr.achievedAt.year}',
                    args: [
                      '${pr.totalSessions}',
                      '${pr.achievedAt.day}/${pr.achievedAt.month}/${pr.achievedAt.year}',
                    ],
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                safeTr(
                  'record.prWeightRepsLine',
                  fallback:
                      '${pr.maxWeightKg.toStringAsFixed(1)} كجم × ${pr.bestRepsAtMaxWeight}',
                  args: [
                    pr.maxWeightKg.toStringAsFixed(1),
                    '${pr.bestRepsAtMaxWeight}',
                  ],
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF102E50),
                ),
              ),
              Text(
                safeTr(
                  'record.pr1RmApprox',
                  fallback: '1RM ≈ ${pr.estimated1RmKg.toStringAsFixed(0)} كجم',
                  args: [pr.estimated1RmKg.toStringAsFixed(0)],
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.newPrimaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyStrengthCard extends StatelessWidget {
  const _EmptyStrengthCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(22.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        children: [
          Icon(Icons.emoji_events_outlined, size: 46.sp, color: Colors.grey[400]),
          SizedBox(height: 10.h),
          Text(
            safeTr(
              'record.noPrsTitle',
              fallback: 'لا توجد أرقام قياسية مسجلة بعد',
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF334155),
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            safeTr(
              'record.noPrsSub',
              fallback:
                  'عند تسجيل أوزانك وعدّاتك في أي تمرين سيحسب السجل أرقامك ومنحنى القوة تلقائياً.',
              context: context,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}
