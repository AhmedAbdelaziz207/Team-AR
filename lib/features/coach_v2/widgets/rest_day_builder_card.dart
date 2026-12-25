import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';

/// Compact 7-day overview strip showing what is already assigned to the selected
/// trainee (workout days vs. rest days) so the coach can arrange e.g.
/// Day 1 Workout, Day 2 Workout, Day 3 Rest at a glance.
class TraineeWeekScheduleStrip extends StatelessWidget {
  const TraineeWeekScheduleStrip({
    super.key,
    required this.daysList,
    required this.assignedDays,
    required this.selectedDayLabel,
    required this.onSelectDay,
  });

  final List<String> daysList;
  final List<WorkoutModel> assignedDays;
  final String selectedDayLabel;
  final ValueChanged<String> onSelectDay;

  @override
  Widget build(BuildContext context) {
    if (assignedDays.isEmpty) return const SizedBox.shrink();

    final Map<String, WorkoutModel> byDay = {
      for (final w in assignedDays)
        if (w.dayOfWeek != null && w.dayOfWeek!.trim().isNotEmpty)
          w.dayOfWeek!.trim(): w,
    };

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_view_week_rounded,
                color: AppColors.newPrimaryColor,
                size: 17.sp,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  safeTr(
                    'coach.weekScheduleOverview',
                    fallback: 'الجدول الأسبوعي الحالي للمتدرب (اضغط على أي يوم للتعديل)',
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.black,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          SizedBox(
            height: 54.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: daysList.length,
              separatorBuilder: (_, __) => SizedBox(width: 6.w),
              itemBuilder: (context, index) {
                final day = daysList[index];
                final assigned = byDay[day];
                final isSelected = selectedDayLabel == day;
                final isRest = assigned?.isRestDay == true;
                final hasPlan = assigned != null;

                const restColor = Color(0xFF0D9488);
                final bgColor = isSelected
                    ? (isRest ? restColor : AppColors.newPrimaryColor)
                    : (isRest
                        ? const Color(0xFFECFDF5)
                        : (hasPlan
                            ? AppColors.newPrimaryColor.withValues(alpha: 0.08)
                            : const Color(0xFFF8FAFC)));
                final borderColor = isSelected
                    ? (isRest ? restColor : AppColors.newPrimaryColor)
                    : (isRest
                        ? restColor.withValues(alpha: 0.4)
                        : (hasPlan
                            ? AppColors.newPrimaryColor.withValues(alpha: 0.35)
                            : Colors.grey.withValues(alpha: 0.2)));

                final String subText;
                if (isRest) {
                  subText = safeTr(
                    'workout.restDayShort',
                    fallback: 'راحة 🔋',
                    context: context,
                  );
                } else if (hasPlan) {
                  subText = safeTr(
                    'workout.exercisesShortCount',
                    args: [assigned.exercises.length.toString()],
                    fallback: '${assigned.exercises.length} تمارين',
                    context: context,
                  );
                } else {
                  subText = safeTr(
                    'coach.unassignedDayShort',
                    fallback: 'غير محدد',
                    context: context,
                  );
                }

                return InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSelectDay(day);
                  },
                  borderRadius: BorderRadius.circular(10.r),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 6.h,
                    ),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          day,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 10.5.sp,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : (isRest
                                    ? const Color(0xFF0F766E)
                                    : AppColors.black),
                          ),
                        ),
                        Text(
                          subText,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 9.sp,
                            fontWeight:
                                hasPlan ? FontWeight.w700 : FontWeight.normal,
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.92)
                                : (isRest
                                    ? restColor
                                    : (hasPlan
                                        ? AppColors.newPrimaryColor
                                        : Colors.grey[500])),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Coach-side Rest Day configuration panel with 1-tap presets and custom notes.
class RestDayBuilderCard extends StatelessWidget {
  const RestDayBuilderCard({
    super.key,
    required this.notesController,
    required this.onApplyPreset,
  });

  final TextEditingController notesController;
  final void Function(String title, String note) onApplyPreset;

  @override
  Widget build(BuildContext context) {
    final presets = <({String label, String title, String note})>[
      (
        label: safeTr(
          'coach.restPresetFull',
          fallback: 'راحة تامة 😴',
          context: context,
        ),
        title: safeTr(
          'coach.restPresetFullTitle',
          fallback: 'يوم راحة تامة واستشفاء',
          context: context,
        ),
        note: safeTr(
          'coach.restPresetFullNote',
          fallback:
              'راحة كاملة بدون مجهود بدني شاق. احرص على شرب 3.5 لتر ماء، الالتزام بوجباتك، والنوم 8 ساعات على الأقل.',
          context: context,
        ),
      ),
      (
        label: safeTr(
          'coach.restPresetActive',
          fallback: 'استشفاء نشط ومشي 🚶',
          context: context,
        ),
        title: safeTr(
          'coach.restPresetActiveTitle',
          fallback: 'استشفاء نشط ومشي خفيف',
          context: context,
        ),
        note: safeTr(
          'coach.restPresetActiveNote',
          fallback:
              'مشي خفيف لمدة 30 دقيقة أو 8,000 خطوة لتنشيط الدورة الدموية دون إجهاد العضلات، مع الالتزام بالنظام الغذائي.',
          context: context,
        ),
      ),
      (
        label: safeTr(
          'coach.restPresetMobility',
          fallback: 'إطالات ومرونة 🧘',
          context: context,
        ),
        title: safeTr(
          'coach.restPresetMobilityTitle',
          fallback: 'يوم راحة وإطالات للمفاصل',
          context: context,
        ),
        note: safeTr(
          'coach.restPresetMobilityNote',
          fallback:
              '15 – 20 دقيقة إطالات خفيفة للظهر والورك والأكتاف + فوم رولر لفك الشد العضلي والاستعداد لليوم القادم.',
          context: context,
        ),
      ),
    ];

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: const Color(0xFF0D9488).withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  Icons.battery_charging_full_rounded,
                  color: const Color(0xFF0F766E),
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      safeTr(
                        'coach.restDaySectionTitle',
                        fallback: 'إعدادات يوم الراحة والاستشفاء',
                        context: context,
                      ),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F766E),
                      ),
                    ),
                    Text(
                      safeTr(
                        'coach.restDaySectionSub',
                        fallback:
                            'سيظهر للمتدرب كبطاقة راحة واضحة في جدوله مع إمكانية الانتقال لليوم التالي بضغطة واحدة.',
                        context: context,
                      ),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5.sp,
                        color: const Color(0xFF115E59),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            safeTr(
              'coach.restQuickPresets',
              fallback: 'قوالب راحة سريعة (اضغط للتعبئة التلقائية):',
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F766E),
            ),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: presets.map((preset) {
              return ActionChip(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onApplyPreset(preset.title, preset.note);
                },
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.4),
                ),
                label: Text(
                  preset.label,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F766E),
                  ),
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 14.h),
          TextField(
            controller: notesController,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5.sp,
              color: AppColors.black,
            ),
            decoration: InputDecoration(
              labelText: safeTr(
                'coach.restNotesLabel',
                fallback: 'توجيهات المدرب للمتدرب في يوم الراحة (اختياري)',
                context: context,
              ),
              hintText: safeTr(
                'coach.restNotesHint',
                fallback:
                    'مثال: مشي 30 دقيقة، شرب 3 لتر ماء، إطالات خفيفة، والالتزام بالبروتين...',
                context: context,
              ),
              floatingLabelBehavior: FloatingLabelBehavior.auto,
              alignLabelWithHint: true,
              filled: true,
              fillColor: Colors.white,
              labelStyle: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                color: const Color(0xFF0F766E),
                fontWeight: FontWeight.w600,
              ),
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                color: Colors.grey[500],
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: BorderSide(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.35),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: BorderSide(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.35),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: const BorderSide(
                  color: Color(0xFF0D9488),
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
