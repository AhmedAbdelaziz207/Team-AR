import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_exercise_alternatives_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_exercise_explainer_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_feature_gate.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:url_launcher/url_launcher.dart';
import '../logic/single_exercise_cubit.dart';
import '../models/exercise_model.dart';
import '../models/exercise_set_log_model.dart';
import '../repos/workout_repository_v2.dart';
import '../widgets/universal_inline_video_player.dart';

class SingleExerciseDetailScreen extends StatelessWidget {
  final ExerciseModel exercise;

  const SingleExerciseDetailScreen({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit =
            SingleExerciseCubit(getIt<WorkoutRepositoryV2>(), exercise);
        _initTrainee(cubit);
        return cubit;
      },
      child: const _SingleExerciseContent(),
    );
  }

  void _initTrainee(SingleExerciseCubit cubit) async {
    final userId = await SharedPreferencesHelper.getString(AppConstants.userId);
    cubit.initExercise(userId ?? 'test_trainee');
  }
}

class _SingleExerciseContent extends StatefulWidget {
  const _SingleExerciseContent();

  @override
  State<_SingleExerciseContent> createState() => _SingleExerciseContentState();
}

class _SingleExerciseContentState extends State<_SingleExerciseContent> {
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SingleExerciseCubit, SingleExerciseState>(
      listener: (context, state) {
        if (state.isSaved) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                safeTr(
                  'workout.exerciseLoggedChamp',
                  fallback: 'تم تسجيل التمرين بنجاح يا بطل! 💪',
                  context: context,
                ),
              ),
              backgroundColor: const Color(0xFF10B981),
            ),
          );
          Navigator.pop(context);
        }
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Colors.red[700],
            ),
          );
        }
      },
      builder: (context, state) {
        final ex = state.exercise;

        return Scaffold(
          backgroundColor: const Color(0xFFF8F9FA),
          appBar: AppBar(
            backgroundColor: AppColors.white,
            elevation: 0,
            leading: const AppBarBackButton(color: AppColors.black),
            title: Text(
              ex.name,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: AppColors.black,
              ),
            ),
            centerTitle: true,
            actions: [
              // Weight Unit Toggle (kg / lbs)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12.w),
                child: Center(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _unitPill(context, 'kg', state.unit == 'kg'),
                        _unitPill(context, 'lbs', state.unit == 'lbs'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: state.isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                      color: AppColors.newPrimaryColor),
                )
              : SingleChildScrollView(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Technique Video & Technical Tip Banner
                      _buildVideoAndTipSection(context, ex),

                      AiFeatureGate(
                        flag: AiFeatureFlag.exerciseAlternatives,
                        builder: (ctx) => Padding(
                          padding: EdgeInsets.only(top: 10.h),
                          child: Wrap(
                            spacing: 8.w,
                            runSpacing: 6.h,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => showAiExerciseAlternativesSheet(
                                  ctx,
                                  exerciseName: ex.name,
                                ),
                                icon: const Icon(Icons.swap_horiz_rounded),
                                label: const Text(
                                  'مفيش أدوات؟ بديل للتمرين',
                                  style: TextStyle(fontFamily: 'Cairo'),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => showAiExerciseExplainerSheet(
                                  ctx,
                                  exercise: ex,
                                ),
                                icon: const Icon(Icons.menu_book_outlined),
                                label: const Text(
                                  'اشرح التكنيك وملاحظة الكابتن',
                                  style: TextStyle(fontFamily: 'Cairo'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      SizedBox(height: 14.h),

                      // 2. Coach Target Parameters Card
                      _buildCoachTargetsCard(context, ex),

                      SizedBox(height: 14.h),

                      // 3. Previous History Card
                      if (state.previousLog != null)
                        _buildPreviousHistoryCard(context, state),

                      SizedBox(height: 16.h),

                      // 4. Current Sets Input Table
                      _buildSetsTable(context, state),

                      SizedBox(height: 18.h),

                      // 5. Effort Rating Selector
                      _buildEffortSelector(context, state),

                      SizedBox(height: 14.h),

                      // 6. Optional Notes to Coach
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: safeTr(
                            'workout.coachNoteOptionalHint',
                            fallback: 'ملاحظة للمدرب (اختياري)...',
                            context: context,
                          ),
                          floatingLabelBehavior: FloatingLabelBehavior.auto,
                          alignLabelWithHint: true,
                          labelStyle: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(
                                color: Colors.grey.withValues(alpha: 0.2)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(
                                color: Colors.grey.withValues(alpha: 0.2)),
                          ),
                        ),
                      ),

                      SizedBox(height: 20.h),

                      // 7. Save Exercise CTA
                      SizedBox(
                        height: 52.h,
                        child: ElevatedButton(
                          onPressed: state.isSaving
                              ? null
                              : () async {
                                  final userId =
                                      await SharedPreferencesHelper.getString(
                                          AppConstants.userId);
                                  if (context.mounted) {
                                    context
                                        .read<SingleExerciseCubit>()
                                        .saveExercise(
                                          userId ?? 'test_trainee',
                                          notes: _notesCtrl.text.isNotEmpty
                                              ? _notesCtrl.text
                                              : null,
                                        );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.newPrimaryColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                            elevation: 2,
                          ),
                          child: state.isSaving
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2.5),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                        Icons.check_circle_outline_rounded,
                                        color: Colors.white),
                                    SizedBox(width: 8.w),
                                    Text(
                                      safeTr(
                                        'workout.saveTodayExerciseBtn',
                                        fallback: 'حفظ تمرين اليوم 💪',
                                        context: context,
                                      ),
                                      style: TextStyle(
                                        fontFamily: 'Cairo',
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      SizedBox(height: 24.h),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _unitPill(BuildContext context, String unit, bool selected) {
    return InkWell(
      onTap: () => context.read<SingleExerciseCubit>().toggleUnit(unit),
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.newPrimaryColor
              : Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Text(
          unit,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            color: selected ? Colors.white : AppColors.black,
          ),
        ),
      ),
    );
  }

  Widget _buildVideoAndTipSection(BuildContext context, ExerciseModel ex) {
    final tipText = (ex.technicalTip != null && ex.technicalTip!.isNotEmpty)
        ? ex.technicalTip!
        : 'HORIZONTAL GRIP!!';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // In-App Embedded Video Player with Floating Amber Cue or Smart Fallback
          _ExerciseVideoPlayerWidget(
            videoUrl: ex.videoGuideUrl,
            tipText: tipText,
            exerciseName: ex.name,
          ),

          // Technical Tip Bottom Bar
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius:
                  BorderRadius.vertical(bottom: Radius.circular(16.r)),
              border: Border(
                top: BorderSide(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_rounded,
                    color: const Color(0xFFD97706), size: 18.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    safeTr(
                      'workout.coachCuePrefix',
                      fallback: 'توجيه المدرب: $tipText',
                      args: [tipText],
                      context: context,
                    ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // كبسولات المعايير الخمسة بتصميم زجاجي مطابق ومطور عن الفيديو المرجعي
  Widget _buildCoachTargetsCard(BuildContext context, ExerciseModel ex) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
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
              Icon(Icons.tune_rounded,
                  color: AppColors.newPrimaryColor, size: 16.sp),
              SizedBox(width: 6.w),
              Text(
                safeTr(
                  'workout.coachLoadParams',
                  fallback: 'معايير الحمل المحددة من المدرب',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.black,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(
                child: _glassParamPill(
                  label: safeTr('workout.setsLabel',
                      fallback: 'المجموعات', context: context),
                  value: '${ex.targetSets}',
                  icon: Icons.layers_rounded,
                  accentColor: const Color(0xFF3B82F6),
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: _glassParamPill(
                  label: safeTr('workout.repsLabel',
                      fallback: 'التكرار', context: context),
                  value: ex.targetRepsRange,
                  icon: Icons.repeat_rounded,
                  accentColor: const Color(0xFF10B981),
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: _glassParamPill(
                  label: safeTr('workout.restLabel',
                      fallback: 'الراحة', context: context),
                  value: '${ex.restSeconds}s',
                  icon: Icons.timer_outlined,
                  accentColor: const Color(0xFFF59E0B),
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: _glassParamPill(
                  label: 'RIR',
                  value: '${ex.rir}',
                  icon: Icons.speed_rounded,
                  accentColor: const Color(0xFF8B5CF6),
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: _glassParamPill(
                  label: 'Tempo',
                  value: ex.tempo,
                  icon: Icons.timelapse_rounded,
                  accentColor: const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _glassParamPill({
    required String label,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 4.w),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16.sp, color: accentColor),
          SizedBox(height: 4.h),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 9.sp,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviousHistoryCard(
      BuildContext context, SingleExerciseState state) {
    final prev = state.previousLog!;
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.newPrimaryColor.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
            color: AppColors.newPrimaryColor.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.history_rounded,
                      color: AppColors.newPrimaryColor, size: 18.sp),
                  SizedBox(width: 6.w),
                  Text(
                    safeTr(
                      'workout.prevSessionRef',
                      fallback: 'أداء الجلسة السابقة (المرجع)',
                      context: context,
                    ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: AppColors.black,
                    ),
                  ),
                ],
              ),
              Text(
                _effortEmoji(context, prev.effortRating),
                style: TextStyle(fontSize: 15.sp),
              ),
            ],
          ),
          SizedBox(height: 10.h),

          // عرض المجموعات السابقة
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: prev.sets.map((s) {
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8.r),
                  border:
                      Border.all(color: Colors.grey.withValues(alpha: 0.15)),
                ),
                child: Text(
                  safeTr(
                    'workout.prevSetSummary',
                    fallback:
                        'م ${s.setNumber}: ${s.weight} ${s.weightUnit} × ${s.reps}',
                    args: ['${s.setNumber}', '${s.weight}', s.weightUnit, '${s.reps}'],
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                    color: AppColors.black,
                  ),
                ),
              );
            }).toList(),
          ),

          SizedBox(height: 12.h),

          // زر النسخ الفوري بلمسة واحدة (1-Tap Copy Previous Performance)
          Builder(
            builder: (ctx) {
              return InkWell(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  ctx.read<SingleExerciseCubit>().copyPreviousPerformance();
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text(
                        safeTr(
                          'workout.prevCopiedToast',
                          fallback:
                              'تم نسخ أداء الجلسة السابقة إلى مجموعات اليوم! 📋',
                          context: ctx,
                        ),
                      ),
                      backgroundColor: AppColors.newPrimaryColor,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(10.r),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  decoration: BoxDecoration(
                    color: AppColors.newPrimaryColor,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.copy_rounded,
                          color: Colors.white, size: 15.sp),
                      SizedBox(width: 8.w),
                      Text(
                        safeTr(
                          'workout.copyPrevOneTapBtn',
                          fallback: 'نسخ الأداء السابق بلمسة واحدة 📋',
                          context: ctx,
                        ),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _effortEmoji(BuildContext context, String rating) {
    switch (rating) {
      case 'easy':
        return safeTr('workout.feelEasy', fallback: '😊 سهل', context: context);
      case 'moderate':
        return safeTr('workout.feelModerate',
            fallback: '💪 متوسط', context: context);
      case 'hard':
        return safeTr('workout.feelHard', fallback: '🔥 صعب', context: context);
      case 'max_effort':
        return safeTr('workout.feelMax',
            fallback: '⚡ أقصى مجهود', context: context);
      default:
        return '💪';
    }
  }

  Widget _buildSetsTable(BuildContext context, SingleExerciseState state) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                safeTr(
                  'workout.currentSets',
                  fallback: 'المجموعات الحالية',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.black,
                ),
              ),
              TextButton.icon(
                onPressed: () => context.read<SingleExerciseCubit>().addSet(),
                icon: Icon(Icons.add_circle_outline_rounded,
                    color: const Color(0xFF10B981), size: 18.sp),
                label: Text(
                  safeTr(
                    'workout.addSetBtn',
                    fallback: 'أضف مجموعة',
                    context: context,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF10B981),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: state.sets.length,
            separatorBuilder: (_, __) => SizedBox(height: 8.h),
            itemBuilder: (context, i) {
              final s = state.sets[i];
              return _SetInputRow(
                index: i,
                setLog: s,
                unit: state.unit,
                canDelete: state.sets.length > 1,
                onWeightChanged: (w) =>
                    context.read<SingleExerciseCubit>().updateSet(i, weight: w),
                onRepsChanged: (r) =>
                    context.read<SingleExerciseCubit>().updateSet(i, reps: r),
                onDelete: () =>
                    context.read<SingleExerciseCubit>().removeSet(i),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEffortSelector(BuildContext context, SingleExerciseState state) {
    final options = [
      {
        'key': 'easy',
        'label': safeTr('workout.feelEasyShort', fallback: 'سهل', context: context),
        'emoji': '😊'
      },
      {
        'key': 'moderate',
        'label': safeTr('workout.feelModerateShort',
            fallback: 'متوسط', context: context),
        'emoji': '💪'
      },
      {
        'key': 'hard',
        'label': safeTr('workout.feelHardShort', fallback: 'صعب', context: context),
        'emoji': '🔥'
      },
      {
        'key': 'max_effort',
        'label':
            safeTr('workout.feelMaxShort', fallback: 'أقصى', context: context),
        'emoji': '⚡'
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          safeTr(
            'workout.howDidItFeel',
            fallback: 'كان إحساسك إيه في التمرين؟',
            context: context,
          ),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            color: AppColors.black,
          ),
        ),
        SizedBox(height: 8.h),
        Row(
          children: options.map((opt) {
            final isSel = state.effortRating == opt['key'];
            return Expanded(
              child: GestureDetector(
                onTap: () => context
                    .read<SingleExerciseCubit>()
                    .setEffortRating(opt['key']!),
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: 4.w),
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  decoration: BoxDecoration(
                    color: isSel
                        ? AppColors.newPrimaryColor.withValues(alpha: 0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(
                      color: isSel
                          ? AppColors.newPrimaryColor
                          : Colors.grey.withValues(alpha: 0.2),
                      width: isSel ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(opt['emoji']!, style: TextStyle(fontSize: 16.sp)),
                      SizedBox(height: 2.h),
                      Text(
                        opt['label']!,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.sp,
                          fontWeight:
                              isSel ? FontWeight.bold : FontWeight.normal,
                          color: isSel
                              ? AppColors.newPrimaryColor
                              : Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _SetInputRow extends StatelessWidget {
  final int index;
  final ExerciseSetLogModel setLog;
  final String unit;
  final bool canDelete;
  final ValueChanged<double> onWeightChanged;
  final ValueChanged<int> onRepsChanged;
  final VoidCallback onDelete;

  const _SetInputRow({
    required this.index,
    required this.setLog,
    required this.unit,
    required this.canDelete,
    required this.onWeightChanged,
    required this.onRepsChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        children: [
          Container(
            width: 26.w,
            height: 26.w,
            decoration: const BoxDecoration(
              color: AppColors.newPrimaryColor,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(width: 8.w),

          // Weight Stepper
          Expanded(
            flex: 5,
            child: _stepperBox(
              label: safeTr(
                'workout.weightUnitField',
                fallback: 'الوزن ($unit)',
                args: [unit],
                context: context,
              ),
              value: '${setLog.weight}',
              onMinus: () {
                HapticFeedback.selectionClick();
                onWeightChanged((setLog.weight - 2.5).clamp(0.0, 500.0));
              },
              onPlus: () {
                HapticFeedback.selectionClick();
                onWeightChanged(setLog.weight + 2.5);
              },
              quickAdd: () {
                HapticFeedback.lightImpact();
                onWeightChanged(setLog.weight + 5.0);
              },
            ),
          ),

          SizedBox(width: 8.w),

          // Reps Stepper
          Expanded(
            flex: 4,
            child: _stepperBox(
              label: safeTr('workout.repsLabel',
                  fallback: 'التكرار', context: context),
              value: '${setLog.reps}',
              onMinus: () {
                HapticFeedback.selectionClick();
                onRepsChanged((setLog.reps - 1).clamp(0, 100));
              },
              onPlus: () {
                HapticFeedback.selectionClick();
                onRepsChanged(setLog.reps + 1);
              },
            ),
          ),

          if (canDelete) ...[
            SizedBox(width: 4.w),
            IconButton(
              icon: Icon(Icons.remove_circle_outline_rounded,
                  color: Colors.red[300], size: 20.sp),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () {
                HapticFeedback.lightImpact();
                onDelete();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepperBox({
    required String label,
    required String value,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
    VoidCallback? quickAdd,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: onMinus,
                borderRadius: BorderRadius.circular(6.r),
                child: Padding(
                  padding: EdgeInsets.all(4.w),
                  child: Icon(Icons.remove_rounded,
                      size: 16.sp, color: AppColors.newPrimaryColor),
                ),
              ),
              Column(
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      color: AppColors.black,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 8.5.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: onPlus,
                borderRadius: BorderRadius.circular(6.r),
                child: Padding(
                  padding: EdgeInsets.all(4.w),
                  child: Icon(Icons.add_rounded,
                      size: 16.sp, color: AppColors.newPrimaryColor),
                ),
              ),
            ],
          ),
          if (quickAdd != null) ...[
            SizedBox(height: 2.h),
            InkWell(
              onTap: quickAdd,
              borderRadius: BorderRadius.circular(4.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 1.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4.r),
                ),
                child: Text(
                  safeTr('workout.quickPlusFive', fallback: '+5 سريع'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 8.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF10B981),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExerciseVideoPlayerWidget extends StatelessWidget {
  final String? videoUrl;
  final String tipText;
  final String exerciseName;

  const _ExerciseVideoPlayerWidget({
    required this.videoUrl,
    required this.tipText,
    required this.exerciseName,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = videoUrl?.trim() ?? '';
    if (trimmedUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            UniversalInlineVideoPlayer(
              videoUrl: trimmedUrl,
              exerciseName: exerciseName,
              isLightMode: false,
            ),
            Positioned(
              top: 10.h,
              right: 10.w,
              child: _buildAmberCue(tipText),
            ),
          ],
        ),
      );
    }

    // Smart Fallback when no coach video is provided (no fake play button)
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildAmberCue(tipText),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: Row(
                  children: [
                    Icon(Icons.verified_rounded,
                        color: const Color(0xFF10B981), size: 12.sp),
                    SizedBox(width: 4.w),
                    Text(
                      safeTr('workout.verifiedTechnique',
                          fallback: 'تكنيك معتمد', context: context),
                      style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 10.sp,
                            color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          Center(
            child: Container(
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
                border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.25)),
              ),
              child: Icon(Icons.fitness_center_rounded,
                  color: const Color(0xFF38BDF8), size: 32.sp),
            ),
          ),
          SizedBox(height: 10.h),
          Text(
            exerciseName,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            safeTr(
              'workout.followCoachTechHint',
              fallback:
                  'اتبع التوجيهات الفنية والـ Tempo والـ RIR المحددة من الكابتن بالأسفل',
              context: context,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Cairo', fontSize: 11.sp, color: Colors.white60),
          ),
          SizedBox(height: 14.h),
          // زر البحث الذكي داخل المتصفح الداخلي للتطبيق
          InkWell(
            onTap: () async {
              HapticFeedback.lightImpact();
              final query = '$exerciseName form tutorial';
              final uri = Uri.parse(
                  'https://www.youtube.com/results?search_query=${Uri.encodeComponent(query)}');
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
              }
            },
            borderRadius: BorderRadius.circular(10.r),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_rounded,
                      color: Colors.red[300], size: 16.sp),
                  SizedBox(width: 6.w),
                  Text(
                    safeTr(
                      'workout.searchYoutubeMore',
                      fallback:
                          'مشاهدة شروحات إضافية للتمرين على YouTube 🔍',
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
          ),
        ],
      ),
    );
  }

  Widget _buildAmberCue(String tipText) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: const Color(0xFFD97706),
        borderRadius: BorderRadius.circular(8.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD97706).withValues(alpha: 0.4),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_rounded, color: Colors.white, size: 14.sp),
          SizedBox(width: 4.w),
          Text(
            tipText,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.sp,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
