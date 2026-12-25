import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';

/// Horizontal selector allowing trainees to inspect any assigned workout day.
class WorkoutDaySwitcherBar extends StatelessWidget {
  const WorkoutDaySwitcherBar({
    super.key,
    required this.workouts,
    required this.selectedIndex,
    required this.onDaySelected,
  });

  final List<WorkoutModel> workouts;
  final int selectedIndex;
  final ValueChanged<int> onDaySelected;

  @override
  Widget build(BuildContext context) {
    if (workouts.length <= 1) return const SizedBox.shrink();

    return SizedBox(
      height: 54.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: workouts.length,
        separatorBuilder: (_, __) => SizedBox(width: 8.w),
        itemBuilder: (context, index) {
          final workout = workouts[index];
          final isSelected = index == selectedIndex;
          final isRest = workout.isRestDay;
          final rawDay = workout.dayOfWeek?.trim();
          final label = (rawDay != null && rawDay.isNotEmpty)
              ? rawDay
              : safeTr(
                  'workout.dayNumber',
                  args: [(index + 1).toString()],
                  fallback: 'اليوم ${index + 1}',
                  context: context,
                );
          const restAccent = Color(0xFF0D9488);
          final activeBg = isRest ? restAccent : AppColors.newPrimaryColor;
          final inactiveBg = isRest ? const Color(0xFFECFDF5) : Colors.white;
          final inactiveBorder = isRest
              ? restAccent.withValues(alpha: 0.35)
              : Colors.grey.withValues(alpha: 0.25);

          return InkWell(
            onTap: () {
              if (!isSelected) {
                HapticFeedback.selectionClick();
                onDaySelected(index);
              }
            },
            borderRadius: BorderRadius.circular(14.r),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: isSelected ? activeBg : inactiveBg,
                borderRadius: BorderRadius.circular(14.r),
                border: Border.all(
                  color: isSelected ? activeBg : inactiveBorder,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: activeBg.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : const [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : (isRest ? const Color(0xFF0F766E) : AppColors.black),
                    ),
                  ),
                  Text(
                    isRest
                        ? safeTr(
                            'workout.restDayShort',
                            fallback: 'راحة 🔋',
                            context: context,
                          )
                        : safeTr(
                            'workout.exercisesShortCount',
                            args: [workout.exercises.length.toString()],
                            fallback: '${workout.exercises.length} تمارين',
                            context: context,
                          ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 9.5.sp,
                      fontWeight: isRest ? FontWeight.w700 : FontWeight.normal,
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.92)
                          : (isRest ? restAccent : Colors.grey[600]),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Non-destructive banner displayed when workout data comes from local cache.
class WorkoutOfflineCacheBanner extends StatelessWidget {
  const WorkoutOfflineCacheBanner({
    super.key,
    required this.onRetry,
  });

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: Colors.amber[900], size: 18.sp),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              safeTr(
                'workout.daySwitcherOffline',
                fallback:
                    'عرض آخر جدول محفوظ محلياً — تعذر المزامنة اللحظية مع الخادم.',
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                color: Colors.amber[900],
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              safeTr('common.refresh', fallback: 'تحديث', context: context),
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
    );
  }
}

/// Secondary quick-action allowing trainees to finish the current day and
/// advance immediately to the next workout day without ticking every exercise.
class AdvanceWorkoutDayButton extends StatefulWidget {
  const AdvanceWorkoutDayButton({
    super.key,
    required this.nextDayLabel,
    required this.onPressed,
  });

  final String nextDayLabel;
  final Future<void> Function() onPressed;

  @override
  State<AdvanceWorkoutDayButton> createState() =>
      _AdvanceWorkoutDayButtonState();
}

class _AdvanceWorkoutDayButtonState extends State<AdvanceWorkoutDayButton> {
  bool _isBusy = false;

  Future<void> _handlePress() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _isBusy ? null : _handlePress,
      icon: _isBusy
          ? SizedBox(
              width: 16.w,
              height: 16.w,
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF059669),
              ),
            )
          : const Icon(
              Icons.skip_next_rounded,
              color: Color(0xFF059669),
            ),
      label: Text(
        safeTr(
          'workout.finishDayAndAdvanceBtn',
          args: [widget.nextDayLabel],
          fallback: 'إنهاء هذا اليوم والانتقال إلى ${widget.nextDayLabel}',
          context: context,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12.5.sp,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF065F46),
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0xFFECFDF5),
        side: BorderSide(
          color: const Color(0xFF10B981).withValues(alpha: 0.45),
        ),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.r),
        ),
      ),
    );
  }
}
