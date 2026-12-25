import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/models/coach_record_note_model.dart';
import 'package:team_ar/features/athletic_record/services/athletic_analytics_engine.dart';
import 'package:team_ar/features/workout_log/model/set_log.dart';
import 'package:team_ar/features/workout_log/model/workout_session.dart';
import 'package:team_ar/features/workout_v2/models/exercise_log_model.dart';
import 'package:team_ar/features/workout_v2/models/exercise_set_log_model.dart';

void main() {
  group('AthleticAnalyticsEngine formulas', () {
    test('estimate1Rm returns exact weight for 1 rep and Epley value for >1 reps',
        () {
      expect(AthleticAnalyticsEngine.estimate1Rm(100, 1), equals(100.0));
      expect(AthleticAnalyticsEngine.estimate1Rm(100, 10),
          closeTo(133.33, 0.05));
      expect(AthleticAnalyticsEngine.estimate1Rm(0, 10), equals(0.0));
    });

    test('computeBmi computes accurate BMI and guards invalid dimensions', () {
      expect(
        AthleticAnalyticsEngine.computeBmi(80, 180),
        closeTo(24.69, 0.05),
      );
      expect(AthleticAnalyticsEngine.computeBmi(null, 180), isNull);
      expect(AthleticAnalyticsEngine.computeBmi(80, 0), isNull);
    });
  });

  group('BodyCheckinModel serialization', () {
    test('round-trips JSON cleanly and computes BMI', () {
      final now = DateTime(2026, 12, 7, 10, 30);
      final original = BodyCheckinModel(
        id: 'chk_1',
        traineeId: 'trainee_1',
        recordedAt: now,
        dateKey: '2026-12-07',
        weightKg: 78.5,
        bodyFatPct: 14.2,
        waistCm: 81.0,
        waterLiters: 3.0,
        sleepHours: 7.5,
        steps: 9200,
        energyLevel: 4,
        painFlag: true,
        painNote: 'شد خفيف في الكتف الأيمن',
        notes: 'تمرين جيد اليوم',
        isSynced: false,
      );

      final parsed = BodyCheckinModel.fromJson(original.toJson());
      expect(parsed.id, equals('chk_1'));
      expect(parsed.weightKg, equals(78.5));
      expect(parsed.painFlag, isTrue);
      expect(parsed.painNote, equals('شد خفيف في الكتف الأيمن'));
      expect(parsed.isSynced, isFalse);
      expect(parsed.computeBmi(180), closeTo(24.22, 0.05));
    });
  });

  group('AthleticAnalyticsEngine.buildSummary', () {
    test('merges V2 (with lbs->kg) & legacy sessions, computes PRs and alerts',
        () {
      final refNow = DateTime(2026, 12, 7, 18, 0);
      final twoDaysAgo = refNow.subtract(const Duration(days: 2));
      final yesterday = refNow.subtract(const Duration(days: 1));

      final v2Logs = [
        ExerciseLogModel(
          id: 'v2_1',
          exerciseId: 'ex_bench',
          traineeId: 't_1',
          date: refNow,
          effortRating: 'hard',
          completed: true,
          sets: const [
            ExerciseSetLogModel(
              setNumber: 1,
              weight: 100,
              weightUnit: 'kg',
              reps: 8,
              isCompleted: true,
            ),
            ExerciseSetLogModel(
              setNumber: 2,
              weight: 220.462,
              weightUnit: 'lbs',
              reps: 6,
              isCompleted: true,
            ),
          ],
        ),
      ];

      final legacySessions = [
        WorkoutSession(
          id: 'leg_1',
          userId: 't_1',
          date: twoDaysAgo,
          createdAt: twoDaysAgo,
          sets: [
            SetLog(
              exerciseId: 10,
              exerciseName: 'Bench Press',
              setNumber: 1,
              weightKg: 90,
              reps: 10,
              feeling: 2,
            ),
          ],
        ),
        WorkoutSession(
          id: 'leg_2',
          userId: 't_1',
          date: yesterday,
          createdAt: yesterday,
          sets: [
            SetLog(
              exerciseId: 20,
              exerciseName: 'Squat',
              setNumber: 1,
              weightKg: 120,
              reps: 5,
              feeling: 3,
            ),
          ],
        ),
      ];

      final checkins = [
        BodyCheckinModel(
          id: 'c_1',
          traineeId: 't_1',
          recordedAt: twoDaysAgo,
          dateKey: '2026-12-05',
          weightKg: 82.0,
          sleepHours: 7.5,
          waterLiters: 2.8,
          energyLevel: 4,
        ),
        BodyCheckinModel(
          id: 'c_2',
          traineeId: 't_1',
          recordedAt: refNow,
          dateKey: '2026-12-07',
          weightKg: 80.5,
          sleepHours: 8.0,
          waterLiters: 3.0,
          energyLevel: 5,
          painFlag: true,
          painNote: 'ألم خفيف بالركبة',
        ),
      ];

      final notes = [
        CoachRecordNoteModel(
          id: 'n_1',
          traineeId: 't_1',
          note: 'استمر على نفس التدرج الأسبوع القادم',
          category: 'workout',
          createdAt: yesterday,
        ),
      ];

      final summary = AthleticAnalyticsEngine.buildSummary(
        traineeId: 't_1',
        traineeName: 'أحمد علي',
        heightCm: 180,
        initialWeightKg: 84.0,
        goal: 'تنشيف وزيادة قوة',
        exerciseNamesById: const {'ex_bench': 'Bench Press'},
        v2Logs: v2Logs,
        legacySessions: legacySessions,
        weeklyMealCounts: const {1: 7, 2: 6, 3: 5},
        v2MealLogsLast7d: 0,
        checkins: checkins,
        coachNotes: notes,
        todayScannedCalories: 1650,
        now: refNow,
      );

      // Timeline merges 1 V2 + 2 legacy = 3 entries, newest first.
      expect(summary.totalWorkoutsLogged, equals(3));
      expect(summary.timeline.first.exerciseName, equals('Bench Press'));

      // lbs (220.462 lbs) converted to ~100.0 kg -> maxWeight ~100kg, reps 8 at max
      final benchPr = summary.personalRecords
          .firstWhere((p) => p.exerciseName == 'Bench Press');
      expect(benchPr.maxWeightKg, closeTo(100.0, 0.2));
      expect(benchPr.totalSessions, equals(2));
      expect(benchPr.progressionPoints.length, equals(2));
      expect(benchPr.progressionPoints.first.maxWeightKg, equals(90.0));
      expect(benchPr.progressionPoints.last.maxWeightKg, closeTo(100.0, 0.2));

      // Streak: twoDaysAgo, yesterday, refNow => 3 consecutive days.
      expect(summary.currentStreakDays, equals(3));
      expect(summary.heatmapCounts.length, equals(28));
      expect(summary.weeklyVolumes.length, equals(6));

      // Weight delta across checkins: 80.5 - 82.0 = -1.5 kg
      expect(summary.latestWeightKg, equals(80.5));
      expect(summary.weightDeltaKg, closeTo(-1.5, 0.01));

      // Active pain alert must trigger urgentAlert for coach + alert insight.
      expect(summary.activePainAlert, isNotNull);
      expect(summary.coachRiskLevel, equals(CoachRiskLevel.urgentAlert));
      expect(
        summary.insights.any((i) => i.severity == InsightSeverity.alert),
        isTrue,
      );
      expect(summary.todayScannedCalories, equals(1650));
    });
  });
}
