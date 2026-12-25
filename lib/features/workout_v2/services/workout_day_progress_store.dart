import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';

/// Persists the trainee's latest explicitly finished workout day locally so
/// moving from Day 1 -> Day 2 works immediately even without checking every set.
class WorkoutDayProgressStore {
  WorkoutDayProgressStore._();

  static const String _prefPrefix = 'workout_v2_last_finished_';

  static Future<void> markDayFinished({
    required String traineeId,
    required String workoutId,
    DateTime? finishedAt,
  }) async {
    final cleanTrainee = traineeId.trim();
    final cleanWorkout = workoutId.trim();
    if (cleanTrainee.isEmpty || cleanWorkout.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'workout_id': cleanWorkout,
        'finished_at': (finishedAt ?? DateTime.now()).toUtc().toIso8601String(),
      };
      await prefs.setString('$_prefPrefix$cleanTrainee', jsonEncode(payload));
    } catch (e) {
      log('WorkoutDayProgressStore.markDayFinished error: $e');
    }
  }

  static Future<({String workoutId, DateTime finishedAt})?> getLastFinished(
    String traineeId,
  ) async {
    final cleanTrainee = traineeId.trim();
    if (cleanTrainee.isEmpty) return null;

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefPrefix$cleanTrainee');
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final workoutId = decoded['workout_id']?.toString().trim() ?? '';
      final finishedAt =
          DateTime.tryParse(decoded['finished_at']?.toString() ?? '')?.toUtc();
      if (workoutId.isEmpty || finishedAt == null) return null;
      return (workoutId: workoutId, finishedAt: finishedAt);
    } catch (e) {
      log('WorkoutDayProgressStore.getLastFinished error: $e');
      return null;
    }
  }

  static Future<void> clear(String traineeId) async {
    final cleanTrainee = traineeId.trim();
    if (cleanTrainee.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefPrefix$cleanTrainee');
    } catch (e) {
      log('WorkoutDayProgressStore.clear error: $e');
    }
  }

  /// Resolves which day index to open next across local finish markers and
  /// cloud `exercise_logs`, picking whichever completion record is newer.
  static int resolveNextDayIndex({
    required List<WorkoutModel> workouts,
    String? lastFinishedWorkoutId,
    DateTime? lastFinishedAt,
    String? lastCloudExerciseId,
    DateTime? lastCloudLogAt,
  }) {
    if (workouts.isEmpty) return 0;

    final localIdx = (lastFinishedWorkoutId != null &&
            lastFinishedWorkoutId.trim().isNotEmpty)
        ? workouts.indexWhere((w) => w.id == lastFinishedWorkoutId.trim())
        : -1;

    final cloudIdx = (lastCloudExerciseId != null &&
            lastCloudExerciseId.trim().isNotEmpty)
        ? workouts.indexWhere(
            (w) => w.exercises.any((ex) => ex.id == lastCloudExerciseId.trim()),
          )
        : -1;

    int? resolvedLastIdx;
    if (localIdx != -1 && cloudIdx != -1) {
      if (lastCloudLogAt != null &&
          lastFinishedAt != null &&
          lastCloudLogAt.toUtc().isAfter(lastFinishedAt.toUtc())) {
        resolvedLastIdx = cloudIdx;
      } else {
        resolvedLastIdx = localIdx;
      }
    } else if (localIdx != -1) {
      resolvedLastIdx = localIdx;
    } else if (cloudIdx != -1) {
      resolvedLastIdx = cloudIdx;
    }

    if (resolvedLastIdx == null) return 0;
    return (resolvedLastIdx + 1) % workouts.length;
  }
}
