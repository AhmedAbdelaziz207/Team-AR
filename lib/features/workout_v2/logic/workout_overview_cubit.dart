import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import '../models/workout_model.dart';
import '../repos/workout_repository_v2.dart';

abstract class WorkoutOverviewState {
  const WorkoutOverviewState();
}

class WorkoutOverviewInitial extends WorkoutOverviewState {
  const WorkoutOverviewInitial();
}

class WorkoutOverviewLoading extends WorkoutOverviewState {
  const WorkoutOverviewLoading();
}

class WorkoutOverviewSuccess extends WorkoutOverviewState {
  final WorkoutModel workout;
  final int totalExercises;
  final int totalSets;
  final String estimatedReps;
  final int currentDayIndex;
  final int totalDaysCount;
  final List<WorkoutModel> allAssignedWorkouts;
  final bool isFromCache;

  const WorkoutOverviewSuccess({
    required this.workout,
    required this.totalExercises,
    required this.totalSets,
    required this.estimatedReps,
    this.currentDayIndex = 0,
    this.totalDaysCount = 1,
    this.allAssignedWorkouts = const [],
    this.isFromCache = false,
  });
}

class WorkoutOverviewRecovery extends WorkoutOverviewState {
  final WorkoutModel nextWorkout;
  final Duration remainingCooldown;
  final DateTime lastWorkoutFinishedAt;
  final int currentDayIndex;
  final int totalDaysCount;
  final List<WorkoutModel> allAssignedWorkouts;
  final bool isFromCache;

  const WorkoutOverviewRecovery({
    required this.nextWorkout,
    required this.remainingCooldown,
    required this.lastWorkoutFinishedAt,
    required this.currentDayIndex,
    required this.totalDaysCount,
    this.allAssignedWorkouts = const [],
    this.isFromCache = false,
  });
}

class WorkoutOverviewEmpty extends WorkoutOverviewState {
  const WorkoutOverviewEmpty();
}

class WorkoutOverviewError extends WorkoutOverviewState {
  final String message;
  const WorkoutOverviewError(this.message);
}

class WorkoutOverviewCubit extends Cubit<WorkoutOverviewState> {
  final WorkoutRepositoryV2 _repo;

  WorkoutOverviewCubit(this._repo) : super(const WorkoutOverviewInitial());

  Future<void> loadOverview(String traineeId) async {
    emit(const WorkoutOverviewLoading());
    try {
      final smartResult = await _repo.getSmartActiveWorkout(traineeId);
      if (isClosed) return;

      if (smartResult.activeWorkout == null) {
        emit(const WorkoutOverviewEmpty());
        return;
      }

      if (smartResult.isRecoveryMode && smartResult.remainingCooldown != null) {
        emit(WorkoutOverviewRecovery(
          nextWorkout: smartResult.activeWorkout!,
          remainingCooldown: smartResult.remainingCooldown!,
          lastWorkoutFinishedAt:
              smartResult.lastWorkoutFinishedAt ?? DateTime.now(),
          currentDayIndex: smartResult.currentDayIndex,
          totalDaysCount: smartResult.totalDaysCount,
          allAssignedWorkouts: smartResult.allAssignedWorkouts,
          isFromCache: smartResult.isFromCache,
        ));
        return;
      }

      emit(
        _buildSuccessState(
          workout: smartResult.activeWorkout!,
          currentDayIndex: smartResult.currentDayIndex,
          totalDaysCount: smartResult.totalDaysCount,
          allAssignedWorkouts: smartResult.allAssignedWorkouts,
          isFromCache: smartResult.isFromCache,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        WorkoutOverviewError(
          safeTr(
            'workout.overviewLoadError',
            fallback:
                'تعذر الاتصال بالخادم لتحميل خطة التمارين، يرجى التحقق من الإنترنت والمحاولة مرة أخرى',
          ),
        ),
      );
    }
  }

  /// تجاوز فترة الراحة واستعراض أو لعب التمرين فوراً
  void unlockWorkoutNow(WorkoutModel workout) {
    final currentRecovery = state is WorkoutOverviewRecovery
        ? state as WorkoutOverviewRecovery
        : null;
    final assigned = currentRecovery != null &&
            currentRecovery.allAssignedWorkouts.isNotEmpty
        ? currentRecovery.allAssignedWorkouts
        : [workout];
    final idx = currentRecovery?.currentDayIndex ?? 0;

    emit(
      _buildSuccessState(
        workout: workout,
        currentDayIndex: idx,
        totalDaysCount: assigned.length,
        allAssignedWorkouts: assigned,
        isFromCache: currentRecovery?.isFromCache ?? false,
      ),
    );
  }

  /// اختيار وتصفح يوم تدريبي معين من الجدول المسند
  void selectWorkoutDay(WorkoutModel workout, int index) {
    final currentAssigned = (state is WorkoutOverviewSuccess)
        ? (state as WorkoutOverviewSuccess).allAssignedWorkouts
        : (state is WorkoutOverviewRecovery)
            ? (state as WorkoutOverviewRecovery).allAssignedWorkouts
            : [workout];
    final isFromCache = (state is WorkoutOverviewSuccess)
        ? (state as WorkoutOverviewSuccess).isFromCache
        : (state is WorkoutOverviewRecovery)
            ? (state as WorkoutOverviewRecovery).isFromCache
            : false;

    emit(
      _buildSuccessState(
        workout: workout,
        currentDayIndex: index,
        totalDaysCount: currentAssigned.length,
        allAssignedWorkouts: currentAssigned,
        isFromCache: isFromCache,
      ),
    );
  }

  /// إنهاء اليوم الحالي مباشرة والانتقال الفوري لليوم التالي بدون اشتراط تحديد كل التمارين
  Future<void> completeCurrentDayAndAdvance(String traineeId) async {
    final current = state;
    if (current is! WorkoutOverviewSuccess || isClosed) return;

    await _repo.markWorkoutDayCompleted(
      traineeId: traineeId,
      workout: current.workout,
    );
    if (isClosed) return;

    final all = current.allAssignedWorkouts;
    if (all.length <= 1) return;
    final nextIdx = (current.currentDayIndex + 1) % all.length;

    emit(
      _buildSuccessState(
        workout: all[nextIdx],
        currentDayIndex: nextIdx,
        totalDaysCount: all.length,
        allAssignedWorkouts: all,
        isFromCache: current.isFromCache,
      ),
    );
  }

  static WorkoutOverviewSuccess _buildSuccessState({
    required WorkoutModel workout,
    required int currentDayIndex,
    required int totalDaysCount,
    required List<WorkoutModel> allAssignedWorkouts,
    required bool isFromCache,
  }) {
    final totalExercises = workout.exercises.length;
    final totalSets = workout.exercises.fold<int>(
      0,
      (sum, e) => sum + e.targetSets,
    );

    final totalRepsMin = workout.exercises.fold<int>(0, (sum, e) {
      final parts = e.targetRepsRange.split('-');
      final minReps = int.tryParse(parts.first.trim()) ?? 8;
      return sum + (minReps * e.targetSets);
    });
    final totalRepsMax = workout.exercises.fold<int>(0, (sum, e) {
      final parts = e.targetRepsRange.split('-');
      final maxReps = int.tryParse(parts.last.trim()) ?? 10;
      return sum + (maxReps * e.targetSets);
    });

    return WorkoutOverviewSuccess(
      workout: workout,
      totalExercises: totalExercises,
      totalSets: totalSets,
      estimatedReps: '$totalRepsMin - $totalRepsMax',
      currentDayIndex: currentDayIndex,
      totalDaysCount: totalDaysCount,
      allAssignedWorkouts: allAssignedWorkouts,
      isFromCache: isFromCache,
    );
  }
}
