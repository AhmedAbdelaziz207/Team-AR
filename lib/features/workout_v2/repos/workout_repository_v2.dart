import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/workout_v2/repos/workout_cache_and_merger.dart';
import 'package:team_ar/features/workout_v2/services/workout_day_progress_store.dart';
import '../models/exercise_log_model.dart';
import '../models/exercise_model.dart';
import '../models/exercise_set_log_model.dart';
import '../models/workout_model.dart';

class WorkoutRepositoryV2 {
  final SupabaseClient? _supabase;

  WorkoutRepositoryV2([SupabaseClient? client]) : _supabase = client;

  SupabaseClient get _client => _supabase ?? Supabase.instance.client;

  /// جلب أحدث تمرين مخصص للمتدرب مع تمارينه المرتبة باستعلام واحد
  Future<WorkoutModel?> getWorkoutForTrainee(String traineeId) async {
    try {
      final workoutRes = await _client
          .from('workouts')
          .select('*, exercises(*)')
          .eq('trainee_id', traineeId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (workoutRes == null) return null;
      return WorkoutModel.fromJson(Map<String, dynamic>.from(workoutRes));
    } catch (e) {
      log('Error getting workout for trainee: $e');
      return null;
    }
  }

  /// جلب كافة خطط وأيام التمارين المسندة للمتدرب (باستعلام موحد + كاش احتياطي)
  Future<List<WorkoutModel>> getAllWorkoutsForTrainee(String traineeId) async {
    try {
      final res = await fetchWorkoutsForTraineeWithStatus(traineeId);
      return res.workouts;
    } catch (e) {
      log('Error getting all workouts for trainee: $e');
      return const [];
    }
  }

  /// يجلب التمارين باستعلام موحد مع إرجاع حالة الكاش، ويرمي الخطأ إذا فشل
  /// الاتصال ولا توجد نسخة مخزنة محلياً حتى لا يختفي الجدول بصمت.
  Future<({List<WorkoutModel> workouts, bool isFromCache})>
      fetchWorkoutsForTraineeWithStatus(String traineeId) async {
    try {
      final workoutsRes = await _client
          .from('workouts')
          .select('*, exercises(*)')
          .eq('trainee_id', traineeId)
          .order('created_at', ascending: false);

      final parsed = (workoutsRes as List)
          .whereType<Map>()
          .map((item) => WorkoutModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();

      final merged = WorkoutCacheAndMerger.mergeEffectiveWorkouts(parsed);
      await WorkoutCacheAndMerger.saveCache(traineeId, merged);

      return (workouts: merged, isFromCache: false);
    } catch (e) {
      log('WorkoutRepositoryV2 network error for $traineeId: $e');
      final cached = await WorkoutCacheAndMerger.loadCache(traineeId);
      if (cached.isNotEmpty) {
        return (workouts: cached, isFromCache: true);
      }
      rethrow;
    }
  }

  /// حفظ يوم تمرين مع جميع تمارينه دفعة واحدة مع تراجع تلقائي عند الفشل
  Future<String?> insertWorkoutWithExercises({
    required WorkoutModel workout,
    required List<ExerciseModel> exercises,
    bool clearStalePdfOnlyRows = false,
  }) async {
    String? createdWorkoutId;
    try {
      final workoutRes = await _client
          .from('workouts')
          .insert(workout.toJson())
          .select('id')
          .single();

      createdWorkoutId = workoutRes['id'] as String?;
      if (createdWorkoutId == null || createdWorkoutId.isEmpty) {
        return null;
      }

      if (exercises.isNotEmpty) {
        final batchPayload = exercises.asMap().entries.map((entry) {
          final ex = entry.value.copyWith(
            workoutId: createdWorkoutId,
            orderIndex: entry.key,
          );
          return ex.toJson();
        }).toList();

        await _client.from('exercises').insert(batchPayload);
      }

      if (clearStalePdfOnlyRows) {
        await _removeEmptyPdfOnlyRows(
          traineeId: workout.traineeId,
          keepWorkoutId: createdWorkoutId,
        );
      }

      await WorkoutCacheAndMerger.invalidateCache(workout.traineeId);
      return createdWorkoutId;
    } catch (e, stack) {
      log('❌ [WorkoutRepositoryV2] insertWorkoutWithExercises failed: $e\n$stack');
      if (createdWorkoutId != null && createdWorkoutId.isNotEmpty) {
        try {
          await _client.from('workouts').delete().eq('id', createdWorkoutId);
        } catch (_) {}
      }
      return null;
    }
  }

  Future<void> _removeEmptyPdfOnlyRows({
    required String traineeId,
    required String keepWorkoutId,
  }) async {
    try {
      final rows = await _client
          .from('workouts')
          .select('id, target_muscles, exercises(id)')
          .eq('trainee_id', traineeId);

      for (final row in (rows as List).whereType<Map>()) {
        final id = row['id']?.toString();
        final exList = row['exercises'] as List?;
        final rawMuscles = row['target_muscles'] as List?;
        final isRestRow = rawMuscles != null &&
            rawMuscles.any((m) => m?.toString() == WorkoutModel.restDayToken);
        if (id != null &&
            id != keepWorkoutId &&
            !isRestRow &&
            (exList == null || exList.isEmpty)) {
          await _client.from('workouts').delete().eq('id', id);
        }
      }
    } catch (e) {
      log('⚠️ [WorkoutRepositoryV2] Failed cleaning stale PDF-only rows: $e');
    }
  }

  /// حذف خطة تمرين للمتدرب
  Future<bool> deleteWorkout(String workoutId, {String? traineeId}) async {
    try {
      await _client.from('exercises').delete().eq('workout_id', workoutId);
      await _client.from('workouts').delete().eq('id', workoutId);
      if (traineeId != null) {
        await WorkoutCacheAndMerger.invalidateCache(traineeId);
      }
      log('✅ [WorkoutRepositoryV2] Workout deleted: $workoutId');
      return true;
    } catch (e) {
      log('❌ [WorkoutRepositoryV2] Error deleting workout: $e');
      return false;
    }
  }

  /// إزالة وإلغاء ملف الـ PDF المرفق للمتدرب
  Future<bool> clearPdfAttachmentForTrainee(String traineeId) async {
    try {
      await _client
          .from('workouts')
          .update({'pdf_attachment_url': null}).eq('trainee_id', traineeId);
      await WorkoutCacheAndMerger.invalidateCache(traineeId);
      log('✅ [WorkoutRepositoryV2] Cleared PDF attachment for trainee: $traineeId');
      return true;
    } catch (e) {
      log('❌ [WorkoutRepositoryV2] Error clearing PDF for trainee: $e');
      return false;
    }
  }

  /// تعيين أو تحديث ملف الـ PDF المرفق للمتدرب
  Future<bool> updatePdfAttachmentForTrainee(
    String traineeId,
    String pdfUrl, {
    String coachId = 'coach',
    String? title,
  }) async {
    final resolvedTitle = title ??
        safeTr('workout.pdfPlanTitle', fallback: 'خطة تدريبية (PDF)');
    try {
      final existing = await _client
          .from('workouts')
          .select('id')
          .eq('trainee_id', traineeId)
          .limit(1);

      if ((existing as List).isEmpty) {
        await _client.from('workouts').insert(
              WorkoutModel(
                id: '',
                coachId: coachId,
                traineeId: traineeId,
                title: resolvedTitle,
                dayOfWeek: 'اليوم الأول',
                pdfAttachmentUrl: pdfUrl,
                createdAt: DateTime.now(),
              ).toJson(),
            );
      } else {
        await _client
            .from('workouts')
            .update({'pdf_attachment_url': pdfUrl}).eq('trainee_id', traineeId);
      }
      await WorkoutCacheAndMerger.invalidateCache(traineeId);
      log('✅ [WorkoutRepositoryV2] Updated PDF attachment for trainee: $traineeId');
      return true;
    } catch (e) {
      log('❌ [WorkoutRepositoryV2] Error updating PDF for trainee: $e');
      return false;
    }
  }

  /// جلب آخر سجل تمرين أنجزه المتدرب
  Future<ExerciseLogModel?> getLastCompletedLog(String traineeId) async {
    try {
      final res = await _client
          .from('exercise_logs')
          .select()
          .eq('trainee_id', traineeId)
          .eq('completed', true)
          .order('date', ascending: false)
          .limit(1)
          .maybeSingle();

      if (res == null) return null;
      return ExerciseLogModel.fromJson(res);
    } catch (e) {
      log('Error getting last completed log: $e');
      return null;
    }
  }

  /// تعليم اليوم التدريبي كمكتمل والانتقال فوراً لليوم التالي دون اشتراط إكمال كل التمارين
  Future<void> markWorkoutDayCompleted({
    required String traineeId,
    required WorkoutModel workout,
  }) async {
    await WorkoutDayProgressStore.markDayFinished(
      traineeId: traineeId,
      workoutId: workout.id,
    );

    if (workout.exercises.isEmpty || traineeId.trim().isEmpty) return;
    try {
      await saveExerciseLog(
        exerciseLog: ExerciseLogModel(
          exerciseId: workout.exercises.last.id,
          traineeId: traineeId,
          date: DateTime.now(),
          effortRating: 'moderate',
          completed: true,
        ),
        sets: const [],
      );
    } catch (e) {
      log('WorkoutRepositoryV2.markWorkoutDayCompleted cloud warning: $e');
    }
  }

  /// النظام الذكي لجلب اليوم التدريبي النشط مع الانتقال الفوري لليوم التالي بعد إنهاء أي يوم
  Future<SmartWorkoutResult> getSmartActiveWorkout(
    String traineeId, {
    int recoveryHours = 0,
  }) async {
    final fetchResult = await fetchWorkoutsForTraineeWithStatus(traineeId);
    final allWorkouts = fetchResult.workouts;
    final isFromCache = fetchResult.isFromCache;

    if (allWorkouts.isEmpty) {
      return SmartWorkoutResult(
        isRecoveryMode: false,
        isFromCache: isFromCache,
      );
    }

    try {
      final localFinished =
          await WorkoutDayProgressStore.getLastFinished(traineeId);
      final lastLog = await getLastCompletedLog(traineeId);

      final nextIndex = WorkoutDayProgressStore.resolveNextDayIndex(
        workouts: allWorkouts,
        lastFinishedWorkoutId: localFinished?.workoutId,
        lastFinishedAt: localFinished?.finishedAt,
        lastCloudExerciseId: lastLog?.exerciseId,
        lastCloudLogAt: lastLog?.date,
      );

      return SmartWorkoutResult(
        isRecoveryMode: false,
        activeWorkout: allWorkouts[nextIndex],
        currentDayIndex: nextIndex,
        totalDaysCount: allWorkouts.length,
        allAssignedWorkouts: allWorkouts,
        isFromCache: isFromCache,
      );
    } catch (e) {
      // Fallback to displaying the fetched/cached workout day if log queries fail.
      log('Error evaluating workout day progression: $e');
      return SmartWorkoutResult(
        isRecoveryMode: false,
        activeWorkout: allWorkouts.first,
        currentDayIndex: 0,
        totalDaysCount: allWorkouts.length,
        allAssignedWorkouts: allWorkouts,
        isFromCache: isFromCache,
      );
    }
  }

  /// جلب تمرين محدد عبر الـ ID
  Future<WorkoutModel?> getWorkoutById(String workoutId) async {
    try {
      final workoutRes = await _client
          .from('workouts')
          .select('*, exercises(*)')
          .eq('id', workoutId)
          .maybeSingle();

      if (workoutRes == null) return null;
      return WorkoutModel.fromJson(Map<String, dynamic>.from(workoutRes));
    } catch (e) {
      log('Error getting workout by id: $e');
      return null;
    }
  }

  /// جلب الأداء السابق لآخر جلسة قام بها المتدرب لهذا التمرين بالذات
  Future<ExerciseLogModel?> getPreviousExerciseLog(
      String exerciseId, String traineeId) async {
    try {
      final logRes = await _client
          .from('exercise_logs')
          .select()
          .eq('exercise_id', exerciseId)
          .eq('trainee_id', traineeId)
          .order('date', ascending: false)
          .limit(1)
          .maybeSingle();

      if (logRes == null) return null;

      final logId = logRes['id'] as String;

      final setsRes = await _client
          .from('exercise_set_logs')
          .select()
          .eq('exercise_log_id', logId)
          .order('set_number', ascending: true);

      final sets = (setsRes as List)
          .map((s) => ExerciseSetLogModel.fromJson(s as Map<String, dynamic>))
          .toList();

      return ExerciseLogModel.fromJson(logRes, sets: sets);
    } catch (e) {
      log('Error getting previous exercise log: $e');
      return null;
    }
  }

  /// حفظ سجل تمرين فردي مع مجموعاته
  Future<bool> saveExerciseLog({
    required ExerciseLogModel exerciseLog,
    required List<ExerciseSetLogModel> sets,
  }) async {
    try {
      final logInsert = await _client
          .from('exercise_logs')
          .insert(exerciseLog.toJson())
          .select()
          .single();

      final logId = logInsert['id'] as String;

      if (sets.isNotEmpty) {
        final setsData = sets.map((s) {
          final json = s.toJson();
          json['exercise_log_id'] = logId;
          return json;
        }).toList();

        await _client.from('exercise_set_logs').insert(setsData);
      }

      return true;
    } catch (e) {
      log('Error saving exercise log: $e');
      return false;
    }
  }

  /// إنشاء يوم تمرين جديد من المدرب
  Future<String?> createWorkout(WorkoutModel workout) async {
    final payload = workout.toJson();
    try {
      final res =
          await _client.from('workouts').insert(payload).select('id').single();

      final createdId = res['id'] as String?;
      await WorkoutCacheAndMerger.invalidateCache(workout.traineeId);
      return createdId;
    } catch (e, stack) {
      log('❌ [WorkoutRepositoryV2] Error creating workout: $e\n$stack');
      return null;
    }
  }

  /// إضافة تمرين إلى جدول معين
  Future<bool> addExercise(ExerciseModel exercise) async {
    final payload = exercise.toJson();
    try {
      await _client.from('exercises').insert(payload);
      return true;
    } catch (e, stack) {
      log('❌ [WorkoutRepositoryV2] Error adding exercise: $e\n$stack');
      return false;
    }
  }

  /// جلب سجلات جميع التمارين لمتدرب معين (للمدرب)
  Future<List<ExerciseLogModel>> getTraineeHistory(String traineeId) async {
    try {
      final logsRes = await _client
          .from('exercise_logs')
          .select('*, exercise_set_logs(*)')
          .eq('trainee_id', traineeId)
          .order('date', ascending: false);

      return (logsRes as List).whereType<Map>().map((raw) {
        final item = Map<String, dynamic>.from(raw);
        final rawSets = item['exercise_set_logs'] as List? ?? const [];
        final sets = rawSets
            .whereType<Map>()
            .map((s) =>
                ExerciseSetLogModel.fromJson(Map<String, dynamic>.from(s)))
            .toList()
          ..sort((a, b) => a.setNumber.compareTo(b.setNumber));

        return ExerciseLogModel.fromJson(item, sets: sets);
      }).toList();
    } catch (e) {
      log('Error getting trainee history: $e');
      return [];
    }
  }
}
