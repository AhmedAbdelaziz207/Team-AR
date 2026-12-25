import 'dart:math' as math;

import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/models/coach_record_note_model.dart';
import 'package:team_ar/features/athletic_record/services/athletic_insights_generator.dart';
import 'package:team_ar/features/athletic_record/services/athletic_workout_aggregator.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/workout_log/model/workout_session.dart';
import 'package:team_ar/features/workout_v2/models/exercise_log_model.dart';

/// Pure O(N) analytics facade coordinating workout aggregation, body metrics,
/// recovery averages, risk evaluation, and insights generation.
class AthleticAnalyticsEngine {
  /// Epley 1RM formula: weight * (1 + reps / 30).
  static double estimate1Rm(double weightKg, int reps) =>
      AthleticWorkoutAggregator.estimate1Rm(weightKg, reps);

  /// Body Mass Index in kg/m².
  static double? computeBmi(double? weightKg, int? heightCm) {
    if (weightKg == null || weightKg <= 0 || heightCm == null || heightCm <= 0) {
      return null;
    }
    final h = heightCm / 100.0;
    return weightKg / (h * h);
  }

  /// Formats a local calendar day as `YYYY-MM-DD`.
  static String dateKey(DateTime dt) => AthleticWorkoutAggregator.dateKey(dt);

  static AthleticRecordSummary buildSummary({
    required String traineeId,
    required String traineeName,
    int? heightCm,
    double? initialWeightKg,
    String? goal,
    required Map<String, String> exerciseNamesById,
    required List<ExerciseLogModel> v2Logs,
    required List<WorkoutSession> legacySessions,
    required Map<int, int> weeklyMealCounts,
    required int v2MealLogsLast7d,
    required List<BodyCheckinModel> checkins,
    required List<CoachRecordNoteModel> coachNotes,
    double todayScannedCalories = 0,
    List<FoodScanResult> recentFoodScans = const [],
    DateTime? now,
  }) {
    final today = AthleticWorkoutAggregator.dayOnly(now ?? DateTime.now());

    final timeline = AthleticWorkoutAggregator.mergeTimeline(
      exerciseNamesById: exerciseNamesById,
      v2Logs: v2Logs,
      legacySessions: legacySessions,
    );

    final sortedCheckins = List<BodyCheckinModel>.from(checkins)
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    final sortedNotes = List<CoachRecordNoteModel>.from(coachNotes)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final personalRecords =
        AthleticWorkoutAggregator.computePersonalRecords(timeline);
    final weeklyVolumes =
        AthleticWorkoutAggregator.computeWeeklyVolumes(timeline, today);
    final heatmapCounts =
        AthleticWorkoutAggregator.computeHeatmap(timeline, sortedCheckins, today);
    final streaks =
        AthleticWorkoutAggregator.computeStreaks(timeline, sortedCheckins, today);

    final double monthlyVolumeKg = weeklyVolumes
        .skip(math.max(0, weeklyVolumes.length - 4))
        .fold<double>(0, (sum, w) => sum + w.volumeKg);

    double? volumeTrendPct;
    if (weeklyVolumes.length >= 2) {
      final curr = weeklyVolumes.last.volumeKg;
      final prev = weeklyVolumes[weeklyVolumes.length - 2].volumeKg;
      if (prev > 0) volumeTrendPct = ((curr - prev) / prev) * 100.0;
    }

    final sevenDaysAgo = today.subtract(const Duration(days: 6));
    final workoutsLast7Days = timeline
        .where((e) => !AthleticWorkoutAggregator.dayOnly(e.date).isBefore(sevenDaysAgo))
        .map((e) => dateKey(e.date))
        .toSet()
        .length;

    final int? daysSinceLastWorkout = timeline.isEmpty
        ? null
        : today
            .difference(AthleticWorkoutAggregator.dayOnly(timeline.first.date))
            .inDays
            .clamp(0, 999);

    final weightEntries = sortedCheckins
        .where((c) => c.weightKg != null && c.weightKg! > 0)
        .toList();
    final double? latestWeightKg =
        weightEntries.isNotEmpty ? weightEntries.first.weightKg : initialWeightKg;

    double? weightDeltaKg;
    if (weightEntries.length >= 2) {
      weightDeltaKg =
          weightEntries.first.weightKg! - weightEntries.last.weightKg!;
    } else if (weightEntries.isNotEmpty &&
        initialWeightKg != null &&
        initialWeightKg > 0) {
      weightDeltaKg = weightEntries.first.weightKg! - initialWeightKg;
    }

    final last7Checkins = sortedCheckins
        .where((c) =>
            !AthleticWorkoutAggregator.dayOnly(c.recordedAt).isBefore(sevenDaysAgo))
        .toList();
    final avgSleepHours7d = _avgField(
      last7Checkins.map((c) => c.sleepHours).whereType<double>(),
    );
    final avgWaterLiters7d = _avgField(
      last7Checkins.map((c) => c.waterLiters).whereType<double>(),
    );
    final avgEnergy7d = _avgField(
      last7Checkins.map((c) => c.energyLevel?.toDouble()).whereType<double>(),
    );

    final painCutoff = today.subtract(const Duration(days: 10));
    BodyCheckinModel? activePainAlert;
    for (final c in sortedCheckins) {
      if (c.painFlag &&
          !AthleticWorkoutAggregator.dayOnly(c.recordedAt).isBefore(painCutoff)) {
        activePainAlert = c;
        break;
      }
    }

    final legacyMealTotal =
        weeklyMealCounts.values.fold<int>(0, (sum, count) => sum + count);
    final double mealCompliancePct =
        (((legacyMealTotal + v2MealLogsLast7d) / 21.0) * 100.0).clamp(0.0, 100.0);

    final int athleticScore = AthleticInsightsGenerator.computeAthleticScore(
      workoutsLast7Days: workoutsLast7Days,
      currentStreakDays: streaks.$1,
      mealCompliancePct: mealCompliancePct,
      checkinsLast7Days: last7Checkins.length,
      avgSleepHours7d: avgSleepHours7d,
      avgWaterLiters7d: avgWaterLiters7d,
      hasPainAlert: activePainAlert != null,
    );

    final riskLevel = AthleticInsightsGenerator.evaluateCoachRisk(
      activePainAlert: activePainAlert,
      daysSinceLastWorkout: daysSinceLastWorkout,
      totalWorkoutsLogged: timeline.length,
      athleticScore: athleticScore,
      avgSleepHours7d: avgSleepHours7d,
      mealCompliancePct: mealCompliancePct,
    );

    final insights = AthleticInsightsGenerator.generateInsights(
      goal: goal,
      timeline: timeline,
      personalRecords: personalRecords,
      activePainAlert: activePainAlert,
      daysSinceLastWorkout: daysSinceLastWorkout,
      currentStreakDays: streaks.$1,
      volumeTrendPct: volumeTrendPct,
      avgSleepHours7d: avgSleepHours7d,
      avgWaterLiters7d: avgWaterLiters7d,
      weightDeltaKg: weightDeltaKg,
      mealCompliancePct: mealCompliancePct,
    );

    return AthleticRecordSummary(
      traineeId: traineeId,
      traineeName: traineeName,
      athleticScore: athleticScore,
      currentStreakDays: streaks.$1,
      longestStreakDays: streaks.$2,
      totalWorkoutsLogged: timeline.length,
      workoutsLast7Days: workoutsLast7Days,
      totalPersonalRecords: personalRecords.length,
      monthlyVolumeKg: monthlyVolumeKg,
      volumeTrendPct: volumeTrendPct,
      heatmapCounts: heatmapCounts,
      weeklyVolumes: weeklyVolumes,
      personalRecords: personalRecords,
      timeline: timeline,
      checkins: sortedCheckins,
      coachNotes: sortedNotes,
      insights: insights,
      activePainAlert: activePainAlert,
      coachRiskLevel: riskLevel,
      daysSinceLastWorkout: daysSinceLastWorkout,
      latestWeightKg: latestWeightKg,
      weightDeltaKg: weightDeltaKg,
      bmi: computeBmi(latestWeightKg, heightCm),
      avgSleepHours7d: avgSleepHours7d,
      avgWaterLiters7d: avgWaterLiters7d,
      avgEnergy7d: avgEnergy7d,
      mealCompliancePct: mealCompliancePct,
      todayScannedCalories: todayScannedCalories,
      recentFoodScans: recentFoodScans,
    );
  }

  static double? _avgField(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) return null;
    final sum = list.fold<double>(0, (a, b) => a + b);
    return sum / list.length;
  }
}
