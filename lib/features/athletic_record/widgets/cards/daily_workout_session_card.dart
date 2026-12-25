import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/daily_workout_session.dart';

/// Displays one full training day with date, overall effort/fatigue, volume,
/// same-day recovery telemetry, and all exercises/sets performed that day.
class DailyWorkoutSessionCard extends StatelessWidget {
  final DailyWorkoutSession session;

  const DailyWorkoutSessionCard({
    super.key,
    required this.session,
  });

  static Color effortColor(int level) {
    switch (level) {
      case 1:
        return const Color(0xFF10B981);
      case 3:
        return const Color(0xFFF59E0B);
      case 4:
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF3B82F6);
    }
  }

  String _formatDayTitle(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(session.date).inDays;
    final dateNumeric =
        '${session.date.day}/${session.date.month}/${session.date.year}';

    if (diff == 0) {
      return '${safeTr('common.today', fallback: 'اليوم', context: context)} • $dateNumeric';
    }
    if (diff == 1) {
      return '${safeTr('common.yesterday', fallback: 'أمس', context: context)} • $dateNumeric';
    }
    final weekday = _weekdayName(context, session.date.weekday);
    return '$weekday • $dateNumeric';
  }

  String _weekdayName(BuildContext context, int weekday) {
    final isAr = isArabicLocale(context);
    const arNames = {
      1: 'الإثنين',
      2: 'الثلاثاء',
      3: 'الأربعاء',
      4: 'الخميس',
      5: 'الجمعة',
      6: 'السبت',
      7: 'الأحد',
    };
    const enNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    return isAr ? (arNames[weekday] ?? '') : (enNames[weekday] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final effColor = effortColor(session.dominantEffortLevel);
    final kgUnit = safeTr('common.kgUnit', fallback: 'كجم', context: context);
    final checkin = session.dayCheckin;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Day Header Banner
          Container(
            padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFF102E50).withValues(alpha: 0.045),
              borderRadius: BorderRadius.vertical(top: Radius.circular(17.r)),
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFF102E50).withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(7.r),
                      decoration: BoxDecoration(
                        color: const Color(0xFF102E50),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Icon(
                        Icons.calendar_today_rounded,
                        color: Colors.white,
                        size: 14.sp,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        _formatDayTitle(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 9.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: effColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        session.dominantEffortLabel,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.bold,
                          color: effColor,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: [
                    _DayStatBadge(
                      icon: Icons.fitness_center_rounded,
                      text: safeTr(
                        'record.dayExercisesCount',
                        fallback: '${session.exercises.length} تمارين',
                        args: ['${session.exercises.length}'],
                        context: context,
                      ),
                      color: const Color(0xFF102E50),
                    ),
                    _DayStatBadge(
                      icon: Icons.layers_rounded,
                      text: safeTr(
                        'record.daySetsCount',
                        fallback: '${session.totalSets} مجموعات',
                        args: ['${session.totalSets}'],
                        context: context,
                      ),
                      color: const Color(0xFF2563EB),
                    ),
                    _DayStatBadge(
                      icon: Icons.bar_chart_rounded,
                      text:
                          '${session.totalVolumeKg.toStringAsFixed(0)} $kgUnit',
                      color: AppColors.newPrimaryColor,
                    ),
                    if (session.prCount > 0)
                      _DayStatBadge(
                        icon: Icons.emoji_events_rounded,
                        text: safeTr(
                          'record.dayPrBadge',
                          fallback: 'رقم قياسي × ${session.prCount}',
                          args: ['${session.prCount}'],
                          context: context,
                        ),
                        color: const Color(0xFFD97706),
                      ),
                    if (checkin?.weightKg != null)
                      _DayStatBadge(
                        icon: Icons.monitor_weight_outlined,
                        text:
                            '${checkin!.weightKg!.toStringAsFixed(1)} $kgUnit',
                        color: const Color(0xFF059669),
                      ),
                    if (checkin?.painFlag == true)
                      _DayStatBadge(
                        icon: Icons.healing_rounded,
                        text: safeTr(
                          'record.painLoggedShort',
                          fallback: 'تنبيه ألم',
                          context: context,
                        ),
                        color: const Color(0xFFDC2626),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // 2. Exercises Performed That Day
          Padding(
            padding: EdgeInsets.all(12.w),
            child: Column(
              children: List.generate(session.exercises.length, (i) {
                final entry = session.exercises[i];
                final isPr = session.prExerciseNames.contains(entry.exerciseName);
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: i == session.exercises.length - 1 ? 0 : 10.h,
                  ),
                  child: _ExerciseDayDetailRow(
                    entry: entry,
                    isPr: isPr,
                    kgUnit: kgUnit,
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayStatBadge extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _DayStatBadge({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.5.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseDayDetailRow extends StatelessWidget {
  final UnifiedWorkoutEntry entry;
  final bool isPr;
  final String kgUnit;

  const _ExerciseDayDetailRow({
    required this.entry,
    required this.isPr,
    required this.kgUnit,
  });

  @override
  Widget build(BuildContext context) {
    final effColor = DailyWorkoutSessionCard.effortColor(entry.effortLevel);

    return Container(
      padding: EdgeInsets.all(11.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(13.r),
        border: Border.all(
          color: isPr
              ? Colors.amber.withValues(alpha: 0.55)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (isPr) ...[
                      Icon(
                        Icons.emoji_events_rounded,
                        size: 15.sp,
                        color: const Color(0xFFD97706),
                      ),
                      SizedBox(width: 4.w),
                    ],
                    Expanded(
                      child: Text(
                        entry.exerciseName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 6.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: effColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  entry.effortLabel,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.sp,
                    fontWeight: FontWeight.bold,
                    color: effColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            safeTr(
              'record.exerciseTopAndVol',
              fallback:
                  'أعلى وزن: ${entry.maxWeightKg.toStringAsFixed(1)} $kgUnit • الحجم: ${entry.totalVolumeKg.toStringAsFixed(0)} $kgUnit',
              args: [
                entry.maxWeightKg.toStringAsFixed(1),
                kgUnit,
                entry.totalVolumeKg.toStringAsFixed(0),
                kgUnit,
              ],
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF64748B),
            ),
          ),
          if (entry.sets.isNotEmpty) ...[
            SizedBox(height: 7.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: entry.sets.map((s) {
                final isBestWeight = s.weightKg > 0 &&
                    (s.weightKg - entry.maxWeightKg).abs() < 0.05;
                return Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: isBestWeight
                        ? AppColors.newPrimaryColor.withValues(alpha: 0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: isBestWeight
                          ? AppColors.newPrimaryColor.withValues(alpha: 0.45)
                          : const Color(0xFFCBD5E1),
                    ),
                  ),
                  child: Text(
                    '#${s.setNumber}: ${s.weightKg.toStringAsFixed(1)} $kgUnit × ${s.reps}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: isBestWeight
                          ? AppColors.newPrimaryColor
                          : const Color(0xFF1E293B),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (entry.coachNote != null &&
              entry.coachNote!.trim().isNotEmpty) ...[
            SizedBox(height: 7.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(
                  color: Colors.amber.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.comment_outlined,
                    size: 13.sp,
                    color: const Color(0xFFB45309),
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      entry.coachNote!.trim(),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.sp,
                        color: const Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
