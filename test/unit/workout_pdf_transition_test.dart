import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/diet_v2/models/diet_plan_model.dart';
import 'package:team_ar/features/workout_v2/logic/workout_overview_cubit.dart';
import 'package:team_ar/features/workout_v2/models/exercise_model.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';
import 'package:team_ar/features/workout_v2/repos/workout_cache_and_merger.dart';
import 'package:team_ar/features/workout_v2/repos/workout_repository_v2.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WorkoutCacheAndMerger (PDF -> Interactive transition)', () {
    test('interactive exercises override prior PDF-only rows on the same day',
        () {
      final oldPdf = WorkoutModel(
        id: 'w-pdf',
        coachId: 'c1',
        traineeId: 't1',
        title: 'خطة PDF قديمة',
        dayOfWeek: 'اليوم الأول',
        pdfAttachmentUrl: 'old_plan.pdf',
        createdAt: DateTime(2026, 11, 1),
        exercises: const [],
      );

      final newerEmptyPdf = WorkoutModel(
        id: 'w-pdf-2',
        coachId: 'c1',
        traineeId: 't1',
        title: 'PDF أحدث بدون تمارين',
        dayOfWeek: 'اليوم الأول',
        pdfAttachmentUrl: 'other_plan.pdf',
        createdAt: DateTime(2026, 12, 2),
        exercises: const [],
      );

      final interactiveBarbell = WorkoutModel(
        id: 'w-int-1',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Push Day - بار',
        dayOfWeek: 'اليوم الأول',
        createdAt: DateTime(2026, 12, 1),
        exercises: const [
          ExerciseModel(
            id: 'ex1',
            workoutId: 'w-int-1',
            name: 'Barbell Bench Press',
            targetSets: 4,
            targetRepsRange: '8-10',
          ),
        ],
      );

      final merged = WorkoutCacheAndMerger.mergeEffectiveWorkouts([
        newerEmptyPdf,
        interactiveBarbell,
        oldPdf,
      ]);

      expect(merged.length, equals(1));
      expect(merged.first.id, equals('w-int-1'));
      expect(merged.first.exercises.single.name, equals('Barbell Bench Press'));
    });

    test('preserves all assigned interactive days in logical day order', () {
      final day2 = WorkoutModel(
        id: 'w2',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Pull Day',
        dayOfWeek: 'اليوم الثاني',
        createdAt: DateTime(2026, 12, 1, 10),
        exercises: const [
          ExerciseModel(id: 'e2', workoutId: 'w2', name: 'Barbell Row'),
        ],
      );
      final day1 = WorkoutModel(
        id: 'w1',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Push Day',
        dayOfWeek: 'اليوم الأول',
        createdAt: DateTime(2026, 12, 1, 9),
        exercises: const [
          ExerciseModel(id: 'e1', workoutId: 'w1', name: 'Barbell Bench'),
        ],
      );

      final merged = WorkoutCacheAndMerger.mergeEffectiveWorkouts([day2, day1]);

      expect(merged.map((w) => w.id).toList(), equals(['w1', 'w2']));
    });

    test('returns latest PDF-only plan when no interactive workouts exist', () {
      final olderPdf = WorkoutModel(
        id: 'p1',
        coachId: 'c1',
        traineeId: 't1',
        title: 'PDF 1',
        pdfAttachmentUrl: 'p1.pdf',
        createdAt: DateTime(2026, 11, 1),
      );
      final newerPdf = WorkoutModel(
        id: 'p2',
        coachId: 'c1',
        traineeId: 't1',
        title: 'PDF 2',
        pdfAttachmentUrl: 'p2.pdf',
        createdAt: DateTime(2026, 11, 15),
      );

      final merged =
          WorkoutCacheAndMerger.mergeEffectiveWorkouts([olderPdf, newerPdf]);

      expect(merged.length, equals(1));
      expect(merged.first.id, equals('p2'));
    });

    test(
        'parses nested Supabase exercises sorted by order_index and caches cleanly',
        () async {
      SharedPreferences.setMockInitialValues({});

      final parsed = WorkoutModel.fromJson({
        'id': 'w10',
        'coach_id': 'c1',
        'trainee_id': 't1',
        'title': 'Full Barbell Day',
        'day_of_week': 'اليوم الأول',
        'created_at': '2026-12-01T12:00:00Z',
        'exercises': [
          {
            'id': 'ex2',
            'workout_id': 'w10',
            'name': 'Barbell Overhead Press',
            'target_sets': 3,
            'order_index': 1,
          },
          {
            'id': 'ex1',
            'workout_id': 'w10',
            'name': 'Barbell Squat',
            'target_sets': 4,
            'order_index': 0,
          },
        ],
      });

      expect(
        parsed.exercises.map((e) => e.name).toList(),
        equals(['Barbell Squat', 'Barbell Overhead Press']),
      );

      await WorkoutCacheAndMerger.saveCache('t1', [parsed]);
      final restored = await WorkoutCacheAndMerger.loadCache('t1');

      expect(restored.length, equals(1));
      expect(restored.first.exercises.length, equals(2));
      expect(restored.first.exercises.first.name, equals('Barbell Squat'));
    });
  });

  group('WorkoutOverviewCubit resilience & day switching', () {
    test('emits WorkoutOverviewError instead of Empty on network failure',
        () async {
      final cubit = WorkoutOverviewCubit(
        _ThrowingWorkoutRepo(),
      );

      await cubit.loadOverview('t1');

      expect(cubit.state, isA<WorkoutOverviewError>());
      await cubit.close();
    });

    test('selectWorkoutDay switches days while preserving allAssignedWorkouts',
        () async {
      final day1 = WorkoutModel(
        id: 'w1',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Day 1',
        dayOfWeek: 'اليوم الأول',
        createdAt: DateTime(2026, 12, 1),
        exercises: const [
          ExerciseModel(id: 'e1', workoutId: 'w1', name: 'Bench Press'),
        ],
      );
      final day2 = WorkoutModel(
        id: 'w2',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Day 2',
        dayOfWeek: 'اليوم الثاني',
        createdAt: DateTime(2026, 12, 1),
        exercises: const [
          ExerciseModel(id: 'e2', workoutId: 'w2', name: 'Deadlift'),
          ExerciseModel(id: 'e3', workoutId: 'w2', name: 'Barbell Row'),
        ],
      );

      final cubit = WorkoutOverviewCubit(
        _StaticWorkoutRepo([day1, day2], isFromCache: true),
      );

      await cubit.loadOverview('t1');
      expect(cubit.state, isA<WorkoutOverviewSuccess>());
      final firstState = cubit.state as WorkoutOverviewSuccess;
      expect(firstState.workout.id, equals('w1'));
      expect(firstState.isFromCache, isTrue);
      expect(firstState.allAssignedWorkouts.length, equals(2));

      cubit.selectWorkoutDay(day2, 1);
      final secondState = cubit.state as WorkoutOverviewSuccess;
      expect(secondState.workout.id, equals('w2'));
      expect(secondState.currentDayIndex, equals(1));
      expect(secondState.totalExercises, equals(2));
      expect(secondState.isFromCache, isTrue);
      expect(secondState.allAssignedWorkouts.length, equals(2));

      await cubit.close();
    });
  });

  group('DietPlanModel nested hydration & cache', () {
    test('parses nested meals and meal_ingredients and round-trips toCacheJson',
        () {
      final plan = DietPlanModel.fromJson({
        'id': 'dp1',
        'trainee_id': 't1',
        'coach_id': 'c1',
        'target_calories': 2500,
        'created_at': '2026-12-01T10:00:00Z',
        'meals': [
          {
            'id': 'm1',
            'diet_plan_id': 'dp1',
            'meal_type': 'breakfast',
            'total_calories': 600,
            'is_consumed': true,
            'meal_ingredients': [
              {
                'id': 'ing1',
                'meal_id': 'm1',
                'name': 'Oats',
                'quantity_unit': '80g',
                'calories': 300,
              },
            ],
          },
        ],
      });

      expect(plan.meals.length, equals(1));
      expect(plan.meals.first.isConsumed, isTrue);
      expect(plan.meals.first.ingredients.single.name, equals('Oats'));

      final cached = DietPlanModel.fromJson(plan.toCacheJson());
      expect(cached.meals.single.ingredients.single.name, equals('Oats'));
      expect(cached.meals.single.isConsumed, isTrue);
    });
  });
}

class _ThrowingWorkoutRepo implements WorkoutRepositoryV2 {
  @override
  Future<SmartWorkoutResult> getSmartActiveWorkout(
    String traineeId, {
    int recoveryHours = 20,
  }) async {
    throw Exception('Simulated Supabase timeout');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StaticWorkoutRepo implements WorkoutRepositoryV2 {
  _StaticWorkoutRepo(this._workouts, {this.isFromCache = false});

  final List<WorkoutModel> _workouts;
  final bool isFromCache;

  @override
  Future<SmartWorkoutResult> getSmartActiveWorkout(
    String traineeId, {
    int recoveryHours = 20,
  }) async {
    return SmartWorkoutResult(
      isRecoveryMode: false,
      activeWorkout: _workouts.first,
      currentDayIndex: 0,
      totalDaysCount: _workouts.length,
      allAssignedWorkouts: _workouts,
      isFromCache: isFromCache,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
