import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';

/// Compact summary banner showing the trainee's real active DB plan IDs
/// so voice/text edits and undo operations target real Supabase records.
class AiActivePlansBanner extends StatelessWidget {
  final String traineeId;
  final AiActivePlansContext? activePlans;

  const AiActivePlansBanner({
    super.key,
    required this.traineeId,
    required this.activePlans,
  });

  @override
  Widget build(BuildContext context) {
    final hasTrainee = traineeId.trim().isNotEmpty;
    final diet = activePlans?.dietPlan;
    final workoutCount = activePlans?.workouts.length ?? 0;

    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: hasTrainee ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color:
              hasTrainee ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        children: [
          Icon(
            hasTrainee ? Icons.verified_user_outlined : Icons.person_search,
            size: 18.sp,
            color:
                hasTrainee ? const Color(0xFF15803D) : const Color(0xFFB45309),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              !hasTrainee
                  ? 'اختر متدرباً من تبويب المحادثة لإسناد الخطط أو تعديلها مباشرة.'
                  : 'الخطة الحية: ${diet != null ? '${diet.targetCalories} سعرة (${diet.targetProtein}ج بروتين)' : 'لا توجد خطة تغذية'} · $workoutCount أيام تمرين',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E293B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Preview card for a generated workout draft with explicit Coach commit button.
class AiWorkoutDraftCard extends StatelessWidget {
  final AiWorkoutPlanDraft draft;
  final bool isBusy;
  final bool canCommit;
  final VoidCallback onCommit;

  const AiWorkoutDraftCard({
    super.key,
    required this.draft,
    required this.isBusy,
    required this.canCommit,
    required this.onCommit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${draft.title} (مسودة)',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13.5.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        ...draft.days.map(
          (day) => Card(
            margin: EdgeInsets.only(top: 6.h),
            child: Padding(
              padding: EdgeInsets.all(10.r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day.dayName,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5.sp,
                    ),
                  ),
                  ...day.exercises.map(
                    (ex) => Text(
                      '• ${ex.nameAr} (${ex.defaultSets} × ${ex.defaultReps})',
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: 8.h),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.newPrimaryColor,
          ),
          onPressed: (!canCommit || isBusy) ? null : onCommit,
          icon: isBusy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_circle_outline, color: Colors.white),
          label: Text(
            canCommit
                ? 'اعتماد وإسناد خطة التمرين للمتدرب'
                : 'اختر متدرباً أولاً لإسناد الخطة',
            style: const TextStyle(
              fontFamily: 'Cairo',
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// Preview card for a generated nutrition draft with mandatory disclaimer and commit CTA.
class AiNutritionDraftCard extends StatelessWidget {
  final AiNutritionPlanDraft draft;
  final bool isBusy;
  final bool canCommit;
  final VoidCallback onCommit;

  const AiNutritionDraftCard({
    super.key,
    required this.draft,
    required this.isBusy,
    required this.canCommit,
    required this.onCommit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFFDBA74)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'مسودة تغذية: ${draft.targetCalories} سعرة '
            '(بروتين ${draft.targetProteinG}ج · كارب ${draft.targetCarbsG}ج · دهون ${draft.targetFatG}ج)',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              fontSize: 12.sp,
            ),
          ),
          SizedBox(height: 6.h),
          ...draft.meals.map(
            (m) => Padding(
              padding: EdgeInsets.only(bottom: 4.h),
              child: Text(
                '${m.title}: ${m.items.join(' + ')}',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 11.sp),
              ),
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            draft.disclaimerAr,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF9A3412),
            ),
          ),
          SizedBox(height: 10.h),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
            ),
            onPressed: (!canCommit || isBusy) ? null : onCommit,
            icon: isBusy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline, color: Colors.white),
            label: Text(
              canCommit
                  ? 'اعتماد وإسناد خطة التغذية للمتدرب'
                  : 'اختر متدرباً أولاً لإسناد الخطة',
              style: const TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
