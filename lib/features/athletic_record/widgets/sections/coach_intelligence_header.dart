import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';

/// Top coach intelligence banner surfacing risk state, pain alerts,
/// quick adherence telemetry, and instant coaching action buttons.
class CoachIntelligenceHeader extends StatelessWidget {
  final AthleticRecordSummary summary;
  final VoidCallback onAddNoteTap;
  final VoidCallback onChatTap;
  final VoidCallback onEditPlanTap;

  const CoachIntelligenceHeader({
    super.key,
    required this.summary,
    required this.onAddNoteTap,
    required this.onChatTap,
    required this.onEditPlanTap,
  });

  (Color, Color, String, IconData) _riskStyle(
      BuildContext context, CoachRiskLevel level) {
    switch (level) {
      case CoachRiskLevel.urgentAlert:
        return (
          const Color(0xFFFEF2F2),
          const Color(0xFFDC2626),
          safeTr('record.riskUrgent',
              fallback: 'تنبيه عاجل للمتابعة', context: context),
          Icons.warning_amber_rounded,
        );
      case CoachRiskLevel.needsAttention:
        return (
          const Color(0xFFFFFBEB),
          const Color(0xFFD97706),
          safeTr('record.riskMonitor',
              fallback: 'يحتاج متابعة قريبة', context: context),
          Icons.visibility_rounded,
        );
      case CoachRiskLevel.onTrack:
        return (
          const Color(0xFFECFDF5),
          const Color(0xFF059669),
          safeTr('record.riskOnTrack',
              fallback: 'ملتزم وعلى المسار الصحيح', context: context),
          Icons.verified_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _riskStyle(context, summary.coachRiskLevel);
    final pain = summary.activePainAlert;
    final daysText = summary.daysSinceLastWorkout == null
        ? safeTr('record.notLogged', fallback: 'لم يُسجّل', context: context)
        : summary.daysSinceLastWorkout == 0
            ? safeTr('common.today', fallback: 'اليوم', context: context)
            : safeTr(
                'record.daysAgoShort',
                fallback: 'منذ ${summary.daysSinceLastWorkout} يوم',
                args: ['${summary.daysSinceLastWorkout}'],
                context: context,
              );
    final sleepText = summary.avgSleepHours7d != null
        ? '${summary.avgSleepHours7d!.toStringAsFixed(1)} ${safeTr('common.hoursShort', fallback: 'س', context: context)}'
        : '—';

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: style.$2.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                decoration: BoxDecoration(
                  color: style.$1,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(style.$4, size: 15.sp, color: style.$2),
                    SizedBox(width: 5.w),
                    Text(
                      style.$3,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.bold,
                        color: style.$2,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                safeTr(
                  'record.perfScoreHeader',
                  fallback: 'مؤشر الأداء: ${summary.athleticScore}%',
                  args: ['${summary.athleticScore}'],
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          if (pain != null) ...[
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.healing_rounded,
                    color: const Color(0xFFDC2626),
                    size: 18.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      safeTr(
                        'record.painCoachBanner',
                        fallback: 'بلاغ ألم من المتدرب (${pain.dateKey}): '
                            '${(pain.painNote?.trim().isNotEmpty ?? false) ? pain.painNote!.trim() : "يرجى مراجعة شدة الأحمال معه"}',
                        args: [
                          pain.dateKey,
                          (pain.painNote?.trim().isNotEmpty ?? false)
                              ? pain.painNote!.trim()
                              : safeTr(
                                  'record.painCoachFallback',
                                  fallback: 'يرجى مراجعة شدة الأحمال معه',
                                  context: context,
                                ),
                        ],
                        context: context,
                      ),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(height: 10.h),
          Row(
            children: [
              _MiniTelemetryTile(
                label: safeTr('record.lastWorkoutTile',
                    fallback: 'آخر تمرين', context: context),
                value: daysText,
              ),
              SizedBox(width: 8.w),
              _MiniTelemetryTile(
                label: safeTr('record.dietAdherenceTile',
                    fallback: 'التزام الأكل', context: context),
                value: '${summary.mealCompliancePct.toStringAsFixed(0)}%',
              ),
              SizedBox(width: 8.w),
              _MiniTelemetryTile(
                label: safeTr('record.avgSleepTitle',
                    fallback: 'متوسط النوم', context: context),
                value: sleepText,
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: _CoachActionButton(
                  icon: Icons.edit_note_rounded,
                  label: safeTr('record.actionAddNote',
                      fallback: 'توجيه بالسجل', context: context),
                  color: const Color(0xFF102E50),
                  onTap: onAddNoteTap,
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: _CoachActionButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: safeTr('record.actionChat',
                      fallback: 'محادثة', context: context),
                  color: const Color(0xFF00A884),
                  onTap: onChatTap,
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: _CoachActionButton(
                  icon: Icons.tune_rounded,
                  label: safeTr('record.actionEditPlan',
                      fallback: 'تعديل الخطة', context: context),
                  color: const Color(0xFFE11D48),
                  onTap: onEditPlanTap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniTelemetryTile extends StatelessWidget {
  final String label;
  final String value;

  const _MiniTelemetryTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.sp,
                color: Colors.grey[600],
              ),
            ),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoachActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CoachActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 6.w),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15.sp, color: color),
            SizedBox(width: 4.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
