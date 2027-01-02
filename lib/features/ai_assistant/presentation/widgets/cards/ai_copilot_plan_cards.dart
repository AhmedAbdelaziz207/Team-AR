import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_plan_diff_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';

class AiCopilotWorkoutCardView extends StatelessWidget {
  final String messageId;
  final CopilotWorkoutDraftCard data;
  final String? fallbackTraineeId;
  final String? fallbackTraineeName;
  final bool isMutating;
  final VoidCallback onEditParams;
  final VoidCallback onCommit;

  const AiCopilotWorkoutCardView({
    super.key,
    required this.messageId,
    required this.data,
    this.fallbackTraineeId,
    this.fallbackTraineeName,
    required this.isMutating,
    required this.onEditParams,
    required this.onCommit,
  });

  @override
  Widget build(BuildContext context) {
    final targetId = (data.traineeId ?? fallbackTraineeId ?? '').trim();
    final targetName = (data.traineeName ?? fallbackTraineeName ?? '').trim();
    final canCommit = targetId.isNotEmpty;

    return CopilotCard(
      color: AiCopilotTokens.surface,
      borderColor: AiCopilotTokens.primaryBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fitness_center_rounded,
                color: AiCopilotTokens.primary,
                size: 18,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  data.draft.title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w800,
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ...data.draft.days.map(
            (day) => Container(
              margin: EdgeInsets.only(bottom: 6.h),
              padding: EdgeInsets.all(10.r),
              decoration: BoxDecoration(
                color: AiCopilotTokens.canvas,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day.dayName,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: AiCopilotTokens.primary,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  ...day.exercises.map(
                    (ex) => Text(
                      '• ${ex.nameAr} — ${ex.defaultSets} × ${ex.defaultReps}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5.sp,
                        color: AiCopilotTokens.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AiCopilotTokens.primary,
                  ),
                  onPressed: (!canCommit || isMutating) ? null : onCommit,
                  child: isMutating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          canCommit
                              ? 'إسناد${targetName.isNotEmpty ? ' لـ $targetName' : ''}'
                              : 'اختار متدرباً أولاً',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              SizedBox(width: 8.w),
              OutlinedButton(
                onPressed: isMutating ? null : onEditParams,
                child: const Text(
                  'عدّل المعطيات',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AiCopilotNutritionCardView extends StatelessWidget {
  final CopilotNutritionDraftCard data;
  final String? fallbackTraineeId;
  final String? fallbackTraineeName;
  final bool isMutating;
  final VoidCallback onEditParams;
  final VoidCallback onCommit;

  const AiCopilotNutritionCardView({
    super.key,
    required this.data,
    this.fallbackTraineeId,
    this.fallbackTraineeName,
    required this.isMutating,
    required this.onEditParams,
    required this.onCommit,
  });

  @override
  Widget build(BuildContext context) {
    final targetId = (data.traineeId ?? fallbackTraineeId ?? '').trim();
    final targetName = (data.traineeName ?? fallbackTraineeName ?? '').trim();
    final canCommit = targetId.isNotEmpty;
    final d = data.draft;
    final isMifflin = data.calculationMethod == 'mifflin_st_jeor';

    return CopilotCard(
      color: AiCopilotTokens.surface,
      borderColor: AiCopilotTokens.accentBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.restaurant_menu_rounded,
                color: AiCopilotTokens.accent,
                size: 18,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  '${d.targetCalories} سعرة · ${d.goal}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w800,
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            'بروتين ${d.targetProteinG} جم · كارب ${d.targetCarbsG} جم · دهون ${d.targetFatG} جم',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: AiCopilotTokens.accent,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            isMifflin
                ? 'محسوبة بدقة بمعادلة Mifflin-St Jeor من ملف المتدرب.'
                : 'تقدير بالوزن فقط (لأن الطول أو السن غير مسجل بالملف).',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.sp,
              color: AiCopilotTokens.inkMuted,
            ),
          ),
          SizedBox(height: 8.h),
          ...d.meals.map(
            (m) => Container(
              margin: EdgeInsets.only(bottom: 6.h),
              padding: EdgeInsets.all(9.r),
              decoration: BoxDecoration(
                color: AiCopilotTokens.canvas,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w700,
                      color: AiCopilotTokens.inkPrimary,
                    ),
                  ),
                  Text(
                    m.items.join(' + '),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.sp,
                      color: AiCopilotTokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            d.disclaimerAr,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 9.5.sp,
              color: AiCopilotTokens.inkMuted,
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AiCopilotTokens.primary,
                  ),
                  onPressed: (!canCommit || isMutating) ? null : onCommit,
                  child: isMutating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          canCommit
                              ? 'إسناد${targetName.isNotEmpty ? ' لـ $targetName' : ''}'
                              : 'اختار متدرباً أولاً',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              SizedBox(width: 8.w),
              OutlinedButton(
                onPressed: isMutating ? null : onEditParams,
                child: const Text(
                  'عدّل المعطيات',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AiCopilotMissingInputsCardView extends StatelessWidget {
  final CopilotMissingPlanInputsCard data;
  final VoidCallback onPickTrainee;
  final VoidCallback onFillManually;

  const AiCopilotMissingInputsCardView({
    super.key,
    required this.data,
    required this.onPickTrainee,
    required this.onFillManually,
  });

  @override
  Widget build(BuildContext context) {
    final isNutrition = data.planType == 'nutrition';
    return CopilotCard(
      color: AiCopilotTokens.accentSoft,
      borderColor: AiCopilotTokens.accentBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isNutrition
                ? 'لتجهيز خطة تغذية حقيقية (بدون تخمين وزن):'
                : 'لتجهيز خطة تمرين مناسبة للمتدرب:',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
              color: AiCopilotTokens.inkPrimary,
            ),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AiCopilotTokens.primary,
                ),
                onPressed: onPickTrainee,
                icon: const Icon(Icons.person_search_rounded,
                    color: Colors.white, size: 17),
                label: const Text(
                  'اختيار متدرب (سحب تلقائي)',
                  style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onFillManually,
                icon: const Icon(Icons.tune_rounded,
                    color: AiCopilotTokens.inkPrimary, size: 17),
                label: const Text(
                  'إدخال المعطيات يدوياً',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AiCopilotDiffCardView extends StatelessWidget {
  final CopilotPlanDiffCard data;
  final bool isMutating;
  final VoidCallback onConfirm;
  final VoidCallback onUndo;

  const AiCopilotDiffCardView({
    super.key,
    required this.data,
    required this.isMutating,
    required this.onConfirm,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    return AiPlanDiffCard(
      revision: data.revision,
      isBusy: isMutating,
      onConfirm: onConfirm,
      onUndo: onUndo,
    );
  }
}
