import 'package:flutter/foundation.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/services/athletic_workout_aggregator.dart';

/// Represents a single calendar day's grouped workout history for a trainee.
@immutable
class DailyWorkoutSession {
  final String dateKey;
  final DateTime date;
  final List<UnifiedWorkoutEntry> exercises;
  final double totalVolumeKg;
  final int totalSets;
  final int dominantEffortLevel;
  final String dominantEffortLabel;
  final int prCount;
  final Set<String> prExerciseNames;
  final BodyCheckinModel? dayCheckin;

  const DailyWorkoutSession({
    required this.dateKey,
    required this.date,
    required this.exercises,
    required this.totalVolumeKg,
    required this.totalSets,
    required this.dominantEffortLevel,
    required this.dominantEffortLabel,
    required this.prCount,
    required this.prExerciseNames,
    this.dayCheckin,
  });
}

/// Groups flat [UnifiedWorkoutEntry] items into chronological [DailyWorkoutSession]
/// cards in O(N) time using HashMaps for O(1) PR and check-in joins.
class DailyWorkoutSessionGrouper {
  DailyWorkoutSessionGrouper._();

  static List<DailyWorkoutSession> groupByDay({
    required List<UnifiedWorkoutEntry> timeline,
    required List<ExercisePersonalRecord> personalRecords,
    required List<BodyCheckinModel> checkins,
  }) {
    if (timeline.isEmpty) return const [];

    // O(1) PR lookup by normalized exercise name
    final Map<String, ExercisePersonalRecord> prByName = {
      for (final pr in personalRecords) pr.exerciseName.trim().toLowerCase(): pr,
    };

    // O(1) same-day check-in lookup by YYYY-MM-DD
    final Map<String, BodyCheckinModel> checkinByDay = {};
    for (final c in checkins) {
      checkinByDay.putIfAbsent(c.dateKey, () => c);
    }

    // Group entries by YYYY-MM-DD preserving newest-first ordering
    final Map<String, List<UnifiedWorkoutEntry>> grouped = {};
    for (final entry in timeline) {
      final key = AthleticWorkoutAggregator.dateKey(entry.date);
      grouped.putIfAbsent(key, () => []).add(entry);
    }

    final List<DailyWorkoutSession> sessions = [];
    grouped.forEach((key, entries) {
      double volume = 0;
      int setsCount = 0;
      int effortSum = 0;
      final Set<String> prNames = {};

      for (final e in entries) {
        volume += e.totalVolumeKg;
        setsCount += e.sets.length;
        effortSum += e.effortLevel.clamp(1, 4);

        final pr = prByName[e.exerciseName.trim().toLowerCase()];
        if (pr != null &&
            e.maxWeightKg > 0 &&
            (pr.maxWeightKg - e.maxWeightKg).abs() < 0.05) {
          prNames.add(e.exerciseName);
        }
      }

      final avgEffort = (effortSum / entries.length).round().clamp(1, 4);
      final dayDate = AthleticWorkoutAggregator.dayOnly(entries.first.date);

      sessions.add(
        DailyWorkoutSession(
          dateKey: key,
          date: dayDate,
          exercises: entries,
          totalVolumeKg: volume,
          totalSets: setsCount,
          dominantEffortLevel: avgEffort,
          dominantEffortLabel: effortLabelForLevel(avgEffort),
          prCount: prNames.length,
          prExerciseNames: prNames,
          dayCheckin: checkinByDay[key],
        ),
      );
    });

    sessions.sort((a, b) => b.date.compareTo(a.date));
    return sessions;
  }

  static String effortLabelForLevel(int level) {
    switch (level) {
      case 1:
        return safeTr('workout.feelEasy', fallback: '😊 سهل');
      case 3:
        return safeTr('workout.feelHard', fallback: '🔥 صعب');
      case 4:
        return safeTr('workout.feelMax', fallback: '⚡ أقصى مجهود');
      default:
        return safeTr('workout.feelModerate', fallback: '💪 متوسط');
    }
  }
}
