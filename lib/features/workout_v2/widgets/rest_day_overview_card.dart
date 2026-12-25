import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';
import 'package:team_ar/features/workout_v2/widgets/universal_inline_video_player.dart';

/// Dedicated trainee-facing view for a Coach-assigned Rest / Active Recovery Day.
class RestDayOverviewCard extends StatefulWidget {
  const RestDayOverviewCard({
    super.key,
    required this.workout,
    required this.hasMultipleDays,
    required this.onCompleteRestDay,
    this.nextWorkout,
    this.nextDayLabel,
  });

  final WorkoutModel workout;
  final bool hasMultipleDays;
  final Future<void> Function() onCompleteRestDay;
  final WorkoutModel? nextWorkout;
  final String? nextDayLabel;

  @override
  State<RestDayOverviewCard> createState() => _RestDayOverviewCardState();
}

class _RestDayOverviewCardState extends State<RestDayOverviewCard> {
  bool _isAdvancing = false;

  Future<void> _handleAdvance() async {
    if (_isAdvancing) return;
    HapticFeedback.mediumImpact();
    setState(() => _isAdvancing = true);
    try {
      await widget.onCompleteRestDay();
    } finally {
      if (mounted) {
        setState(() => _isAdvancing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final workout = widget.workout;
    final displayTitle = workout.title.trim().isNotEmpty
        ? workout.title.trim()
        : safeTr(
            'workout.restDayDefaultTitle',
            fallback: 'يوم راحة واستشفاء عضلي',
            context: context,
          );
    final coachNotes = workout.restDayNotes?.trim();
    final hasCoachNotes = coachNotes != null && coachNotes.isNotEmpty;
    final introUrl = workout.introVideoUrl?.trim();
    final hasVideo = introUrl != null && introUrl.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Recovery Hero Banner
        Container(
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22.r),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0D9488).withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 5.h,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.battery_charging_full_rounded,
                          color: Colors.white,
                          size: 14.sp,
                        ),
                        SizedBox(width: 5.w),
                        Text(
                          safeTr(
                            'workout.restDayBadge',
                            fallback: 'يوم راحة معتمد من المدرب',
                            context: context,
                          ),
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (workout.dayOfWeek != null &&
                      workout.dayOfWeek!.trim().isNotEmpty) ...[
                    const Spacer(),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        workout.dayOfWeek!.trim(),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Container(
                    width: 52.w,
                    height: 52.w,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.self_improvement_rounded,
                      color: Colors.white,
                      size: 30.sp,
                    ),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Text(
                      displayTitle,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              Text(
                safeTr(
                  'workout.restDayDefaultMessage',
                  fallback:
                      'العضلات تنمو وتستعيد قوتها أثناء الراحة. حافظ على شرب الماء، التزم بوجباتك، واحصل على نوم عميق لتعود أقوى في التمرين القادم.',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  color: Colors.white.withValues(alpha: 0.94),
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),

        if (hasCoachNotes) ...[
          SizedBox(height: 14.h),
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDFA),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: const Color(0xFF0D9488).withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.tips_and_updates_rounded,
                  color: const Color(0xFF0F766E),
                  size: 20.sp,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        safeTr(
                          'workout.restDayCoachGuidance',
                          fallback: 'توجيهات المدرب ليوم الراحة',
                          context: context,
                        ),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F766E),
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        coachNotes,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.sp,
                          color: const Color(0xFF134E4A),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        // 2. Optional Stretching / Mobility Video from Coach
        if (hasVideo) ...[
          SizedBox(height: 14.h),
          UniversalInlineVideoPlayer(
            videoUrl: introUrl,
            exerciseName: displayTitle,
          ),
        ],

        // 3. Recovery Checklist Tips
        SizedBox(height: 14.h),
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: Colors.grey.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                safeTr(
                  'workout.recoveryTipsTitle',
                  fallback: 'أساسيات الاستشفاء اليوم',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.black,
                ),
              ),
              SizedBox(height: 12.h),
              _RecoveryTipRow(
                icon: Icons.water_drop_rounded,
                color: const Color(0xFF0284C7),
                text: safeTr(
                  'workout.recoveryTipWater',
                  fallback: 'اشرب 3 – 4 لتر ماء لتسريع تجديد الخلايا العضلية.',
                  context: context,
                ),
              ),
              SizedBox(height: 10.h),
              _RecoveryTipRow(
                icon: Icons.restaurant_rounded,
                color: const Color(0xFFEA580C),
                text: safeTr(
                  'workout.recoveryTipProtein',
                  fallback:
                      'التزم باحتياجك اليومي من البروتين حتى في أيام الراحة.',
                  context: context,
                ),
              ),
              SizedBox(height: 10.h),
              _RecoveryTipRow(
                icon: Icons.bedtime_rounded,
                color: const Color(0xFF6366F1),
                text: safeTr(
                  'workout.recoveryTipSleep',
                  fallback: 'احرص على 7 – 9 ساعات نوم عميق لرفع هرمون الاستشفاء.',
                  context: context,
                ),
              ),
            ],
          ),
        ),

        // 4. Next Workout Preview Card
        if (widget.nextWorkout != null) ...[
          SizedBox(height: 14.h),
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: AppColors.newPrimaryColor.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: AppColors.newPrimaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    widget.nextWorkout!.isRestDay
                        ? Icons.battery_charging_full_rounded
                        : Icons.fitness_center_rounded,
                    color: AppColors.newPrimaryColor,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        safeTr(
                          'workout.nextWorkoutPreviewTitle',
                          fallback: 'اليوم القادم في جدولك',
                          context: context,
                        ),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5.sp,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${widget.nextDayLabel ?? widget.nextWorkout!.dayOfWeek ?? ''} — ${widget.nextWorkout!.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                          color: AppColors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        // 5. Primary Action Button: Confirm Rest Day & Advance
        if (widget.hasMultipleDays) ...[
          SizedBox(height: 18.h),
          SizedBox(
            height: 52.h,
            child: ElevatedButton.icon(
              onPressed: _isAdvancing ? null : _handleAdvance,
              icon: _isAdvancing
                  ? SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: const CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.2,
                      ),
                    )
                  : Icon(
                      Icons.check_circle_outline_rounded,
                      color: Colors.white,
                      size: 20.sp,
                    ),
              label: Text(
                safeTr(
                  'workout.confirmRestAndAdvanceBtn',
                  args: [widget.nextDayLabel ?? ''],
                  fallback:
                      'تمت الراحة — الانتقال إلى ${widget.nextDayLabel ?? 'اليوم التالي'}',
                  context: context,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                disabledBackgroundColor:
                    const Color(0xFF0D9488).withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
                elevation: 2,
              ),
            ),
          ),
        ],

        SizedBox(height: 24.h),
      ],
    );
  }
}

class _RecoveryTipRow extends StatelessWidget {
  const _RecoveryTipRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(7.w),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(icon, color: color, size: 17.sp),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 2.h),
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                color: const Color(0xFF334155),
                height: 1.45,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
