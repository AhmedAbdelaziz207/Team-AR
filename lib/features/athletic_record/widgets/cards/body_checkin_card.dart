import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';

class BodyHeadlineCard extends StatelessWidget {
  final double? latestWeightKg;
  final double? bmi;
  final String? bmiLabel;
  final double? bodyFatPct;

  const BodyHeadlineCard({
    super.key,
    required this.latestWeightKg,
    required this.bmi,
    required this.bmiLabel,
    required this.bodyFatPct,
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
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _MetricCol(
            label: safeTr('record.currentWeight',
                fallback: 'الوزن الحالي', context: context),
            value: latestWeightKg != null
                ? '${latestWeightKg!.toStringAsFixed(1)} ${safeTr('common.kgUnit', fallback: 'كجم', context: context)}'
                : '—',
          ),
          _MetricCol(
            label: safeTr('record.bmiLabel',
                fallback: 'مؤشر الكتلة BMI', context: context),
            value: bmi != null ? '${bmi!.toStringAsFixed(1)} ($bmiLabel)' : '—',
          ),
          _MetricCol(
            label: safeTr('record.bodyFatLabel',
                fallback: 'نسبة الدهون', context: context),
            value:
                bodyFatPct != null ? '${bodyFatPct!.toStringAsFixed(1)}%' : '—',
          ),
        ],
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  final String label;
  final String value;
  const _MetricCol({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10.5.sp,
            color: Colors.grey[600],
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13.5.sp,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}

class RecoveryMetricChip extends StatelessWidget {
  final String emoji;
  final String label;
  final String value;

  const RecoveryMetricChip({
    super.key,
    required this.emoji,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
        ),
        child: Column(
          children: [
            Text(emoji, style: TextStyle(fontSize: 18.sp)),
            SizedBox(height: 2.h),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BodyCircumferencesCard extends StatelessWidget {
  final BodyCheckinModel checkin;
  const BodyCircumferencesCard({super.key, required this.checkin});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(13.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
      ),
      child: Wrap(
        spacing: 12.w,
        runSpacing: 8.h,
        children: [
          if (checkin.waistCm != null)
            Text(
              safeTr(
                'record.waistTag',
                fallback: 'الوسط: ${checkin.waistCm!.toStringAsFixed(1)} سم',
                args: [checkin.waistCm!.toStringAsFixed(1)],
                context: context,
              ),
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          if (checkin.chestCm != null)
            Text(
              safeTr(
                'record.chestTag',
                fallback: 'الصدر: ${checkin.chestCm!.toStringAsFixed(1)} سم',
                args: [checkin.chestCm!.toStringAsFixed(1)],
                context: context,
              ),
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          if (checkin.armCm != null)
            Text(
              safeTr(
                'record.armTag',
                fallback: 'الذراع: ${checkin.armCm!.toStringAsFixed(1)} سم',
                args: [checkin.armCm!.toStringAsFixed(1)],
                context: context,
              ),
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          if (checkin.thighCm != null)
            Text(
              safeTr(
                'record.thighTag',
                fallback: 'الفخذ: ${checkin.thighCm!.toStringAsFixed(1)} سم',
                args: [checkin.thighCm!.toStringAsFixed(1)],
                context: context,
              ),
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
        ],
      ),
    );
  }
}

class CheckinHistoryCard extends StatelessWidget {
  final BodyCheckinModel checkin;
  final bool canDelete;
  final VoidCallback onDelete;

  const CheckinHistoryCard({
    super.key,
    required this.checkin,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(13.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: checkin.painFlag
              ? Colors.red.withValues(alpha: 0.35)
              : Colors.grey.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                checkin.dateKey,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF102E50),
                ),
              ),
              SizedBox(width: 8.w),
              Icon(
                checkin.isSynced
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_upload_outlined,
                size: 15.sp,
                color: checkin.isSynced
                    ? const Color(0xFF10B981)
                    : Colors.amber[700],
              ),
              const Spacer(),
              if (canDelete)
                InkWell(
                  onTap: onDelete,
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 18.sp,
                    color: Colors.grey[500],
                  ),
                ),
            ],
          ),
          SizedBox(height: 6.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              if (checkin.weightKg != null)
                _TinyTag(
                  '⚖️ ${checkin.weightKg!.toStringAsFixed(1)} ${safeTr('common.kgUnit', fallback: 'كجم', context: context)}',
                ),
              if (checkin.sleepHours != null)
                _TinyTag(
                  '😴 ${checkin.sleepHours!.toStringAsFixed(1)} ${safeTr('common.hoursShort', fallback: 'س', context: context)}',
                ),
              if (checkin.waterLiters != null)
                _TinyTag(
                  '💧 ${checkin.waterLiters!.toStringAsFixed(1)} ${safeTr('common.litersUnit', fallback: 'لتر', context: context)}',
                ),
              if (checkin.steps != null)
                _TinyTag(
                  '👟 ${checkin.steps} ${safeTr('common.stepsUnit', fallback: 'خطوة', context: context)}',
                ),
              if (checkin.energyLevel != null)
                _TinyTag(
                  safeTr(
                    'record.energyBadge',
                    fallback: '⚡ طاقة ${checkin.energyLevel}/5',
                    args: ['${checkin.energyLevel}'],
                    context: context,
                  ),
                ),
            ],
          ),
          if (checkin.painFlag) ...[
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Text(
                safeTr(
                  'record.painFlagPrefix',
                  fallback:
                      '⚠️ ألم/إصابة: ${checkin.painNote?.isNotEmpty == true ? checkin.painNote! : "مُسجّل"}',
                  args: [
                    checkin.painNote?.isNotEmpty == true
                        ? checkin.painNote!
                        : safeTr(
                            'record.painRecordedDefault',
                            fallback: 'مُسجّل',
                            context: context,
                          ),
                  ],
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          if (checkin.notes != null && checkin.notes!.trim().isNotEmpty) ...[
            SizedBox(height: 6.h),
            Text(
              checkin.notes!.trim(),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                color: Colors.grey[700],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  final String text;
  const _TinyTag(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11.sp,
          color: const Color(0xFF334155),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
