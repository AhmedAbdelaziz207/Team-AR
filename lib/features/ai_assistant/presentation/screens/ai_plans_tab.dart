import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_plans_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_plan_diff_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_exercise_alternatives_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_voice_command_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_voice_service.dart';

/// Tab covering Features 11 (workout draft), 12 (nutrition draft + disclaimer),
/// 13 (text edit diff + undo), 14 (exercise alternatives), and 17 (voice commands).
class AiPlansTab extends StatefulWidget {
  final String coachId;
  final String traineeId;
  final AiVoiceService voiceService;

  const AiPlansTab({
    super.key,
    required this.coachId,
    required this.traineeId,
    required this.voiceService,
  });

  @override
  State<AiPlansTab> createState() => _AiPlansTabState();
}

class _AiPlansTabState extends State<AiPlansTab> {
  final TextEditingController _weightCtrl = TextEditingController(text: '78');
  String _goal = 'تخسيس';
  int _days = 3;
  String _level = 'beginner';

  @override
  void dispose() {
    _weightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flags = AiFeatureFlagsService.instance;
    final canWorkout = flags.isEnabled(AiFeatureFlag.workoutPlanGenerator);
    final canNutrition = flags.isEnabled(AiFeatureFlag.nutritionPlanGenerator);
    final canVoice = flags.isEnabled(AiFeatureFlag.voiceCommands);
    final canEdit = flags.isEnabled(AiFeatureFlag.planVoiceTextEdit);
    final canAlt = flags.isEnabled(AiFeatureFlag.exerciseAlternatives);

    return BlocBuilder<AiPlansCubit, AiPlansState>(
      builder: (context, state) {
        return ListView(
          padding: EdgeInsets.all(12.r),
          children: [
            if (state.isBusy) const AiLoadingSkeleton(rows: 2),
            if (state.errorMessage != null) ...[
              AiErrorRetryCard(message: state.errorMessage!),
              SizedBox(height: 8.h),
            ],
            if (state.infoMessage != null) ...[
              Container(
                padding: EdgeInsets.all(10.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  state.infoMessage!,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
                ),
              ),
              SizedBox(height: 8.h),
            ],
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                if (canWorkout)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF102E50),
                    ),
                    onPressed: state.isBusy
                        ? null
                        : () => context.read<AiPlansCubit>().generateWorkout(
                              userId: widget.coachId,
                              goal: _goal,
                              daysPerWeek: _days,
                              level: _level,
                              equipment: const ['dumbbell', 'bodyweight'],
                            ),
                    icon: const Icon(Icons.fitness_center, color: Colors.white),
                    label: const Text(
                      'مسودة تمرين',
                      style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
                    ),
                  ),
                if (canNutrition)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F766E),
                    ),
                    onPressed: state.isBusy
                        ? null
                        : () => context.read<AiPlansCubit>().generateNutrition(
                              userId: widget.coachId,
                              goal: _goal,
                              weightKg:
                                  double.tryParse(_weightCtrl.text.trim()) ??
                                      75,
                              restrictions: const [],
                            ),
                    icon: const Icon(Icons.restaurant_menu, color: Colors.white),
                    label: const Text(
                      'مسودة تغذية',
                      style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
                    ),
                  ),
                if (canVoice || canEdit)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.newPrimaryColor,
                    ),
                    onPressed: state.isBusy
                        ? null
                        : () async {
                            final transcript = await showAiVoiceCommandSheet(
                              context,
                              voiceService: widget.voiceService,
                            );
                            if (!context.mounted || transcript == null) return;
                            await context
                                .read<AiPlansCubit>()
                                .parseCommandToPreview(
                                  coachId: widget.coachId,
                                  traineeId: widget.traineeId,
                                  planId: '',
                                  transcript: transcript,
                                  currentPlan: {
                                    'goal': _goal,
                                    'target_calories':
                                        state.nutritionDraft?.targetCalories ??
                                            2000,
                                  },
                                );
                          },
                    icon: const Icon(Icons.mic_rounded, color: Colors.white),
                    label: const Text(
                      'أمر صوتي / تعديل',
                      style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
                    ),
                  ),
                if (canAlt)
                  OutlinedButton.icon(
                    onPressed: () => showAiExerciseAlternativesSheet(
                      context,
                      exerciseName: 'ضغط صدر بالبار',
                      primaryMuscle: 'chest',
                    ),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: const Text(
                      'مفيش أدوات؟',
                      style: TextStyle(fontFamily: 'Cairo'),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _goal,
                    decoration: const InputDecoration(labelText: 'الهدف'),
                    items: const [
                      DropdownMenuItem(value: 'تخسيس', child: Text('تخسيس')),
                      DropdownMenuItem(value: 'تضخيم', child: Text('تضخيم')),
                      DropdownMenuItem(value: 'لياقة', child: Text('لياقة')),
                    ],
                    onChanged: (v) => setState(() => _goal = v ?? 'تخسيس'),
                  ),
                ),
                SizedBox(width: 8.w),
                SizedBox(
                  width: 90.w,
                  child: TextField(
                    controller: _weightCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'الوزن'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _days,
                    decoration: const InputDecoration(labelText: 'أيام/أسبوع'),
                    items: const [
                      DropdownMenuItem(value: 3, child: Text('3 أيام')),
                      DropdownMenuItem(value: 4, child: Text('4 أيام')),
                      DropdownMenuItem(value: 5, child: Text('5 أيام')),
                    ],
                    onChanged: (v) => setState(() => _days = v ?? 3),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _level,
                    decoration: const InputDecoration(labelText: 'المستوى'),
                    items: const [
                      DropdownMenuItem(value: 'beginner', child: Text('مبتدئ')),
                      DropdownMenuItem(
                        value: 'intermediate',
                        child: Text('متوسط'),
                      ),
                      DropdownMenuItem(value: 'advanced', child: Text('متقدم')),
                    ],
                    onChanged: (v) => setState(() => _level = v ?? 'beginner'),
                  ),
                ),
              ],
            ),
            if (state.pendingRevision != null) ...[
              SizedBox(height: 14.h),
              AiPlanDiffCard(
                revision: state.pendingRevision!,
                isBusy: state.isBusy,
                onConfirm: () => context
                    .read<AiPlansCubit>()
                    .confirmPendingRevision(coachId: widget.coachId),
                onCancel: () =>
                    context.read<AiPlansCubit>().cancelPendingRevision(),
              ),
            ],
            if (state.lastAppliedRevision != null &&
                state.lastAppliedRevision!.status == 'applied') ...[
              SizedBox(height: 10.h),
              AiPlanDiffCard(
                revision: state.lastAppliedRevision!,
                isBusy: state.isBusy,
                onUndo: () => context
                    .read<AiPlansCubit>()
                    .undoLastApplied(coachId: widget.coachId),
              ),
            ],
            if (state.workoutDraft != null) ...[
              SizedBox(height: 14.h),
              Text(
                '${state.workoutDraft!.title} (مسودة)',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              ...state.workoutDraft!.days.map(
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
                            style:
                                TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            if (state.nutritionDraft != null) ...[
              SizedBox(height: 14.h),
              Container(
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: const Color(0xFFFDBA74)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مسودة تغذية: ${state.nutritionDraft!.targetCalories} سعرة '
                      '(بروتين ${state.nutritionDraft!.targetProteinG}ج · كارب ${state.nutritionDraft!.targetCarbsG}ج · دهون ${state.nutritionDraft!.targetFatG}ج)',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                        fontSize: 12.sp,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    ...state.nutritionDraft!.meals.map(
                      (m) => Padding(
                        padding: EdgeInsets.only(bottom: 4.h),
                        child: Text(
                          '${m.title}: ${m.items.join(' + ')}',
                          style:
                              TextStyle(fontFamily: 'Cairo', fontSize: 11.sp),
                        ),
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      state.nutritionDraft!.disclaimerAr,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF9A3412),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
