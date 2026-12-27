import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_fusion_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_submit_change_request_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_fusion_service.dart';
import 'package:team_ar/features/workout_v2/models/exercise_model.dart';

/// Active-Workout Exercise Explainer: translates RIR/Tempo/Coach Note into
/// clear Egyptian Arabic and routes any swap/pain requests to the Coach.
Future<void> showAiExerciseExplainerSheet(
  BuildContext context, {
  required ExerciseModel exercise,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AiExerciseExplainerSheet(exercise: exercise),
  );
}

class _AiExerciseExplainerSheet extends StatefulWidget {
  final ExerciseModel exercise;
  const _AiExerciseExplainerSheet({required this.exercise});

  @override
  State<_AiExerciseExplainerSheet> createState() =>
      _AiExerciseExplainerSheetState();
}

class _AiExerciseExplainerSheetState extends State<_AiExerciseExplainerSheet> {
  bool _isLoading = false;
  AiExerciseExplanationData? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final userId = AiFeatureFlagsService.instance.currentUserId ?? '';
    final ex = widget.exercise;
    final res = await getIt<AiFusionService>().explainExercise(
      userId: userId,
      exerciseName: ex.name,
      targetSets: ex.targetSets,
      targetReps: ex.targetRepsRange,
      tempo: ex.tempo,
      rir: ex.rir,
      coachTip: ex.technicalTip ?? '',
    );
    if (!mounted) return;
    switch (res) {
      case AiSuccess(:final data):
        setState(() {
          _isLoading = false;
          _data = data;
        });
      case AiFailure(:final message):
        setState(() {
          _isLoading = false;
          _error = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    return Container(
      constraints: BoxConstraints(maxHeight: 0.75.sh),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'شرح التكنيك وتعليمات الكابتن: ${ex.name}',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 10.h),
              if (_isLoading)
                const AiLoadingSkeleton(rows: 3)
              else if (_error != null)
                AiErrorRetryCard(message: _error!, onRetry: _load)
              else if (_data != null) ...[
                Text(
                  _data!.explanationAr,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5.sp,
                    height: 1.4,
                  ),
                ),
                if (_data!.stepsAr.isNotEmpty) ...[
                  SizedBox(height: 10.h),
                  ..._data!.stepsAr.map(
                    (s) => Padding(
                      padding: EdgeInsets.only(bottom: 5.h),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            size: 17,
                            color: Color(0xFF0F766E),
                          ),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              s,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                SizedBox(height: 10.h),
                Container(
                  padding: EdgeInsets.all(10.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFFFDBA74)),
                  ),
                  child: Text(
                    'ملاحظة الكابتن المبسطة: ${_data!.coachNoteSimplifiedAr}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF9A3412),
                    ),
                  ),
                ),
              ],
              SizedBox(height: 14.h),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.newPrimaryColor,
                ),
                onPressed: () async {
                  final ok = await showAiSubmitChangeRequestDialog(
                    context,
                    initialType: 'workout_swap',
                    initialTitle: 'طلب مراجعة/استبدال تمرين: ${ex.name}',
                  );
                  if (!context.mounted || ok != true) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'وصل طلبك لصندوق الكابتن للمراجعة والقرار.',
                        style: TextStyle(fontFamily: 'Cairo'),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.send_outlined),
                label: const Text(
                  'اطلب تعديل أو بلّغ عن ألم للكابتن (القرار للكابتن)',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
