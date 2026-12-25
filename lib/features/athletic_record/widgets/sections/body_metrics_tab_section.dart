import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/widgets/cards/body_checkin_card.dart';
import 'package:team_ar/features/athletic_record/widgets/charts/athletic_charts.dart';

/// Body composition, weight trend graph, 7-day recovery averages,
/// circumferences, and historical check-ins.
class BodyMetricsTabSection extends StatelessWidget {
  final AthleticRecordSummary summary;
  final bool isCoachView;
  final VoidCallback onAddCheckinTap;
  final ValueChanged<String> onDeleteCheckin;

  const BodyMetricsTabSection({
    super.key,
    required this.summary,
    required this.isCoachView,
    required this.onAddCheckinTap,
    required this.onDeleteCheckin,
  });

  String _bmiCategory(BuildContext context, double bmi) {
    if (bmi < 18.5) {
      return safeTr('record.bmiUnderweight',
          fallback: 'نحافة', context: context);
    }
    if (bmi < 25) {
      return safeTr('record.bmiIdeal', fallback: 'مثالي', context: context);
    }
    if (bmi < 30) {
      return safeTr('record.bmiOverweight',
          fallback: 'وزن زائد', context: context);
    }
    return safeTr('record.bmiHigh', fallback: 'مؤشر مرتفع', context: context);
  }

  @override
  Widget build(BuildContext context) {
    final weightPoints = summary.checkins
        .where((c) => c.weightKg != null && c.weightKg! > 0)
        .toList()
        .reversed
        .toList();

    BodyCheckinModel? latestMeasurements;
    for (final c in summary.checkins) {
      if (c.waistCm != null ||
          c.chestCm != null ||
          c.armCm != null ||
          c.thighCm != null ||
          c.bodyFatPct != null) {
        latestMeasurements = c;
        break;
      }
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 90.h),
      children: [
        BodyHeadlineCard(
          latestWeightKg: summary.latestWeightKg,
          bmi: summary.bmi,
          bmiLabel: summary.bmi != null
              ? _bmiCategory(context, summary.bmi!)
              : null,
          bodyFatPct: latestMeasurements?.bodyFatPct,
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                safeTr('record.weightTrendTitle',
                    fallback: 'منحنى وزن الجسم', context: context),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              SizedBox(height: 8.h),
              TrendLineChart(
                values: weightPoints.map((e) => e.weightKg!).toList(),
                labels: weightPoints
                    .map((e) => '${e.recordedAt.day}/${e.recordedAt.month}')
                    .toList(),
                lineColor: const Color(0xFF10B981),
                unitSuffix: safeTr('common.kgUnit',
                    fallback: 'كجم', context: context),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            RecoveryMetricChip(
              emoji: '😴',
              label: safeTr('record.avgSleepTitle',
                  fallback: 'متوسط النوم', context: context),
              value: summary.avgSleepHours7d != null
                  ? '${summary.avgSleepHours7d!.toStringAsFixed(1)} ${safeTr('common.hoursShort', fallback: 'س', context: context)}'
                  : '—',
            ),
            SizedBox(width: 8.w),
            RecoveryMetricChip(
              emoji: '💧',
              label: safeTr('record.avgWaterTitle',
                  fallback: 'متوسط المياه', context: context),
              value: summary.avgWaterLiters7d != null
                  ? '${summary.avgWaterLiters7d!.toStringAsFixed(1)} ${safeTr('common.litersUnit', fallback: 'لتر', context: context)}'
                  : '—',
            ),
            SizedBox(width: 8.w),
            RecoveryMetricChip(
              emoji: '⚡',
              label: safeTr('record.energyTileLabel',
                  fallback: 'الطاقة', context: context),
              value: summary.avgEnergy7d != null
                  ? '${summary.avgEnergy7d!.toStringAsFixed(1)} / 5'
                  : '—',
            ),
          ],
        ),
        if (latestMeasurements != null) ...[
          SizedBox(height: 12.h),
          BodyCircumferencesCard(checkin: latestMeasurements),
        ],
        SizedBox(height: 16.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                safeTr(
                  'record.checkinsListTitle',
                  fallback:
                      'سجل القياسات والفحوصات (${summary.checkins.length})',
                  args: ['${summary.checkins.length}'],
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
            if (!isCoachView)
              TextButton.icon(
                onPressed: onAddCheckinTap,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  safeTr('record.newLogBtn',
                      fallback: 'تسجيل جديد', context: context),
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 6.h),
        if (summary.checkins.isEmpty)
          Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Text(
              isCoachView
                  ? safeTr(
                      'record.emptyMetricsCoach',
                      fallback:
                          'لم يقم المتدرب بتسجيل قياسات جسم أو استشفاء بعد.',
                      context: context,
                    )
                  : safeTr(
                      'record.emptyMetricsTrainee',
                      fallback:
                          'ابدأ بتسجيل وزنك ونومك وشرب المياه اليوم بالضغط على زر «تسجيل اليوم».',
                      context: context,
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                color: Colors.grey[600],
              ),
            ),
          )
        else
          ...summary.checkins.map(
            (c) => CheckinHistoryCard(
              checkin: c,
              canDelete: !isCoachView,
              onDelete: () => onDeleteCheckin(c.id),
            ),
          ),
      ],
    );
  }
}
