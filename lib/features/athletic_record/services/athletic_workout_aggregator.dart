import 'dart:math' as math;

import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/workout_log/model/set_log.dart';
import 'package:team_ar/features/workout_log/model/workout_session.dart';
import 'package:team_ar/features/workout_v2/models/exercise_log_model.dart';
import 'package:team_ar/features/workout_v2/models/exercise_set_log_model.dart';

/// Aggregates V2 exercise logs, legacy sessions, PR curves, weekly volume
/// tonnage, 28-day activity heatmaps, and consistency streaks in O(N).
class AthleticWorkoutAggregator {
  static const double _lbsToKgFactor = 0.45359237;

  /// Epley 1RM formula: weight * (1 + reps / 30).
  static double estimate1Rm(double weightKg, int reps) {
    if (weightKg <= 0) return 0;
    if (reps <= 1) return weightKg;
    return weightKg * (1 + reps / 30.0);
  }

  /// Formats a local calendar day as `YYYY-MM-DD`.
  static String dateKey(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  static DateTime dayOnly(DateTime dt) {
    final l = dt.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static (int, String) _effortFromV2(String raw) {
    switch (raw.toLowerCase().trim()) {
      case 'easy':
        return (1, safeTr('workout.feelEasy', fallback: 'سهل 😊'));
      case 'hard':
        return (3, safeTr('workout.feelHard', fallback: 'صعب 🔥'));
      case 'max':
        return (4, safeTr('workout.feelMax', fallback: 'أقصى حد ⚡'));
      default:
        return (2, safeTr('workout.feelModerate', fallback: 'متوسط 💪'));
    }
  }

  static (int, String) _effortFromLegacy(int? feeling) {
    switch (feeling) {
      case 1:
        return (1, safeTr('workout.feelEasy', fallback: 'سهل 😊'));
      case 3:
        return (3, safeTr('workout.feelHard', fallback: 'صعب 🔥'));
      case 4:
        return (4, safeTr('workout.feelMax', fallback: 'أقصى حد ⚡'));
      default:
        return (2, safeTr('workout.feelModerate', fallback: 'متوسط 💪'));
    }
  }

  static List<UnifiedWorkoutEntry> mergeTimeline({
    required Map<String, String> exerciseNamesById,
    required List<ExerciseLogModel> v2Logs,
    required List<WorkoutSession> legacySessions,
  }) {
    final List<UnifiedWorkoutEntry> entries = [];

    for (final log in v2Logs) {
      final rawSets = log.sets;
      final List<ExerciseSetLogModel> effective = rawSets
          .where((s) => s.isCompleted || s.reps > 0 || s.weight > 0)
          .toList();
      final sourceSets = effective.isNotEmpty ? effective : rawSets;

      final unifiedSets = sourceSets.map((s) {
        final isLbs = s.weightUnit.toLowerCase().trim() == 'lbs';
        final weightKg = isLbs ? s.weight * _lbsToKgFactor : s.weight;
        return UnifiedSetEntry(setNumber: s.setNumber, weightKg: weightKg, reps: s.reps);
      }).toList()
        ..sort((a, b) => a.setNumber.compareTo(b.setNumber));

      double maxWeight = 0;
      double totalVol = 0;
      double best1Rm = 0;
      for (final s in unifiedSets) {
        if (s.weightKg > maxWeight) maxWeight = s.weightKg;
        totalVol += s.volumeKg;
        final est = estimate1Rm(s.weightKg, s.reps);
        if (est > best1Rm) best1Rm = est;
      }

      final effort = _effortFromV2(log.effortRating);
      final name = exerciseNamesById[log.exerciseId]?.trim().isNotEmpty == true
          ? exerciseNamesById[log.exerciseId]!.trim()
          : safeTr('record.aggStrengthFallback', fallback: 'تمرين القوة');

      entries.add(
        UnifiedWorkoutEntry(
          id: log.id ?? '${log.exerciseId}_${log.date.toIso8601String()}',
          exerciseName: name,
          date: log.date.toLocal(),
          sets: unifiedSets,
          totalVolumeKg: totalVol,
          maxWeightKg: maxWeight,
          estimated1RmKg: best1Rm,
          effortLevel: effort.$1,
          effortLabel: effort.$2,
          coachNote: log.coachFeedbackNotes,
          source: WorkoutSourceType.v2,
        ),
      );
    }

    for (final session in legacySessions) {
      if (session.sets.isEmpty) continue;
      final Map<String, List<SetLog>> byExercise = {};
      for (final s in session.sets) {
        final label = (s.exerciseName?.trim().isNotEmpty == true)
            ? s.exerciseName!.trim()
            : safeTr(
                'record.aggExerciseNum',
                fallback: 'تمرين #${s.exerciseId}',
                args: ['${s.exerciseId}'],
              );
        byExercise.putIfAbsent(label, () => []).add(s);
      }

      byExercise.forEach((exerciseName, rawSets) {
        rawSets.sort((a, b) => a.setNumber.compareTo(b.setNumber));
        final unifiedSets = rawSets
            .map((s) => UnifiedSetEntry(
                  setNumber: s.setNumber,
                  weightKg: s.weightKg,
                  reps: s.reps,
                ))
            .toList();

        double maxWeight = 0;
        double totalVol = 0;
        double best1Rm = 0;
        int maxFeeling = 2;
        for (var i = 0; i < unifiedSets.length; i++) {
          final s = unifiedSets[i];
          if (s.weightKg > maxWeight) maxWeight = s.weightKg;
          totalVol += s.volumeKg;
          final est = estimate1Rm(s.weightKg, s.reps);
          if (est > best1Rm) best1Rm = est;
          final f = rawSets[i].feeling ?? 0;
          if (f > maxFeeling) maxFeeling = f;
        }
        final effort = _effortFromLegacy(maxFeeling);
        entries.add(
          UnifiedWorkoutEntry(
            id: '${session.id ?? session.date.toIso8601String()}_$exerciseName',
            exerciseName: exerciseName,
            date: (session.createdAt ?? session.date).toLocal(),
            sets: unifiedSets,
            totalVolumeKg: totalVol,
            maxWeightKg: maxWeight,
            estimated1RmKg: best1Rm,
            effortLevel: effort.$1,
            effortLabel: effort.$2,
            coachNote: session.notes,
            source: WorkoutSourceType.legacy,
          ),
        );
      });
    }

    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  }

  static List<ExercisePersonalRecord> computePersonalRecords(
    List<UnifiedWorkoutEntry> timeline,
  ) {
    final Map<String, List<UnifiedWorkoutEntry>> grouped = {};
    final Map<String, String> displayNames = {};

    for (final entry in timeline) {
      final norm = entry.exerciseName.trim().toLowerCase();
      displayNames.putIfAbsent(norm, () => entry.exerciseName.trim());
      grouped.putIfAbsent(norm, () => []).add(entry);
    }

    final List<ExercisePersonalRecord> records = [];
    grouped.forEach((normKey, items) {
      final chronological = List<UnifiedWorkoutEntry>.from(items)
        ..sort((a, b) => a.date.compareTo(b.date));

      double maxWeight = 0;
      int bestRepsAtMax = 0;
      double best1Rm = 0;
      double bestSetVol = 0;
      DateTime achievedAt = chronological.last.date;
      final List<ProgressionPoint> points = [];

      for (final e in chronological) {
        points.add(
          ProgressionPoint(
            date: e.date,
            maxWeightKg: e.maxWeightKg,
            volumeKg: e.totalVolumeKg,
            est1RmKg: e.estimated1RmKg,
          ),
        );
        for (final s in e.sets) {
          if (s.weightKg > maxWeight ||
              (s.weightKg == maxWeight && s.reps > bestRepsAtMax)) {
            maxWeight = s.weightKg;
            bestRepsAtMax = s.reps;
            achievedAt = e.date;
          }
          if (s.volumeKg > bestSetVol) bestSetVol = s.volumeKg;
          final est = estimate1Rm(s.weightKg, s.reps);
          if (est > best1Rm) best1Rm = est;
        }
      }

      if (maxWeight <= 0 && bestSetVol <= 0) return;

      records.add(
        ExercisePersonalRecord(
          exerciseName: displayNames[normKey] ?? normKey,
          maxWeightKg: maxWeight,
          bestRepsAtMaxWeight: bestRepsAtMax,
          estimated1RmKg: best1Rm,
          bestSetVolumeKg: bestSetVol,
          totalSessions: chronological.length,
          achievedAt: achievedAt,
          progressionPoints: points,
        ),
      );
    });

    records.sort((a, b) {
      final weightCmp = b.maxWeightKg.compareTo(a.maxWeightKg);
      return weightCmp != 0 ? weightCmp : b.totalSessions.compareTo(a.totalSessions);
    });
    return records;
  }

  static List<WeeklyVolumePoint> computeWeeklyVolumes(
    List<UnifiedWorkoutEntry> timeline,
    DateTime today,
  ) {
    const int weeksCount = 6;
    final List<double> volumes = List.filled(weeksCount, 0);
    final List<Set<String>> daysPerWeek =
        List.generate(weeksCount, (_) => <String>{});

    for (final entry in timeline) {
      final day = dayOnly(entry.date);
      final diffDays = today.difference(day).inDays;
      if (diffDays < 0 || diffDays >= weeksCount * 7) continue;
      final idx = (weeksCount - 1) - (diffDays ~/ 7);
      volumes[idx] += entry.totalVolumeKg;
      daysPerWeek[idx].add(dateKey(day));
    }

    return List.generate(weeksCount, (i) {
      final weeksAgo = (weeksCount - 1) - i;
      final label = weeksAgo == 0
          ? safeTr('record.aggThisWeek', fallback: 'الأسبوع')
          : weeksAgo == 1
              ? safeTr('record.aggLastWeek', fallback: 'السابق')
              : safeTr(
                  'record.aggWeeksAgo',
                  fallback: 'قبل $weeksAgo',
                  args: ['$weeksAgo'],
                );
      return WeeklyVolumePoint(
        weekLabel: label,
        volumeKg: volumes[i],
        sessionsCount: daysPerWeek[i].length,
      );
    });
  }

  static Map<String, int> computeHeatmap(
    List<UnifiedWorkoutEntry> timeline,
    List<BodyCheckinModel> checkins,
    DateTime today,
  ) {
    final Map<String, int> rawCounts = {};
    for (final e in timeline) {
      final k = dateKey(e.date);
      rawCounts[k] = (rawCounts[k] ?? 0) + 1;
    }
    for (final c in checkins) {
      rawCounts[c.dateKey] = math.max(rawCounts[c.dateKey] ?? 0, 1);
    }

    final Map<String, int> heatmap = {};
    for (int offset = 27; offset >= 0; offset--) {
      final k = dateKey(today.subtract(Duration(days: offset)));
      final count = rawCounts[k] ?? 0;
      heatmap[k] = count == 0
          ? 0
          : count == 1
              ? 1
              : count <= 3
                  ? 2
                  : 3;
    }
    return heatmap;
  }

  static (int, int) computeStreaks(
    List<UnifiedWorkoutEntry> timeline,
    List<BodyCheckinModel> checkins,
    DateTime today,
  ) {
    final Set<DateTime> activeDays = {
      for (final e in timeline) dayOnly(e.date),
      for (final c in checkins) dayOnly(c.recordedAt),
    };
    if (activeDays.isEmpty) return (0, 0);

    var cursor = activeDays.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    int currentStreak = 0;
    while (activeDays.contains(cursor)) {
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final sortedDays = activeDays.toList()..sort();
    int longest = 1;
    int run = 1;
    for (var i = 1; i < sortedDays.length; i++) {
      if (sortedDays[i].difference(sortedDays[i - 1]).inDays == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }
    return (currentStreak, longest);
  }
}
