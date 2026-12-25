import 'package:flutter/foundation.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/models/coach_record_note_model.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

enum CoachRiskLevel { onTrack, needsAttention, urgentAlert }

enum InsightSeverity { positive, info, warning, alert }

enum WorkoutSourceType { v2, legacy }

@immutable
class UnifiedSetEntry {
  final int setNumber;
  final double weightKg;
  final int reps;

  const UnifiedSetEntry({
    required this.setNumber,
    required this.weightKg,
    required this.reps,
  });

  double get volumeKg => weightKg * reps;
}

@immutable
class UnifiedWorkoutEntry {
  final String id;
  final String exerciseName;
  final DateTime date;
  final List<UnifiedSetEntry> sets;
  final double totalVolumeKg;
  final double maxWeightKg;
  final double estimated1RmKg;
  final String effortLabel;
  final int effortLevel; // 1..4
  final String? coachNote;
  final WorkoutSourceType source;

  const UnifiedWorkoutEntry({
    required this.id,
    required this.exerciseName,
    required this.date,
    required this.sets,
    required this.totalVolumeKg,
    required this.maxWeightKg,
    required this.estimated1RmKg,
    required this.effortLabel,
    required this.effortLevel,
    this.coachNote,
    required this.source,
  });
}

@immutable
class ProgressionPoint {
  final DateTime date;
  final double maxWeightKg;
  final double volumeKg;
  final double est1RmKg;

  const ProgressionPoint({
    required this.date,
    required this.maxWeightKg,
    required this.volumeKg,
    required this.est1RmKg,
  });
}

@immutable
class ExercisePersonalRecord {
  final String exerciseName;
  final double maxWeightKg;
  final int bestRepsAtMaxWeight;
  final double estimated1RmKg;
  final double bestSetVolumeKg;
  final int totalSessions;
  final DateTime achievedAt;
  final List<ProgressionPoint> progressionPoints;

  const ExercisePersonalRecord({
    required this.exerciseName,
    required this.maxWeightKg,
    required this.bestRepsAtMaxWeight,
    required this.estimated1RmKg,
    required this.bestSetVolumeKg,
    required this.totalSessions,
    required this.achievedAt,
    required this.progressionPoints,
  });
}

@immutable
class WeeklyVolumePoint {
  final String weekLabel;
  final double volumeKg;
  final int sessionsCount;

  const WeeklyVolumePoint({
    required this.weekLabel,
    required this.volumeKg,
    required this.sessionsCount,
  });
}

@immutable
class AthleticInsight {
  final String title;
  final String body;
  final InsightSeverity severity;
  final bool forCoachOnly;

  const AthleticInsight({
    required this.title,
    required this.body,
    required this.severity,
    this.forCoachOnly = false,
  });
}

@immutable
class AthleticRecordSummary {
  final String traineeId;
  final String traineeName;
  final int athleticScore; // 0..100
  final int currentStreakDays;
  final int longestStreakDays;
  final int totalWorkoutsLogged;
  final int workoutsLast7Days;
  final int totalPersonalRecords;
  final double monthlyVolumeKg;
  final double? volumeTrendPct;
  final Map<String, int> heatmapCounts; // YYYY-MM-DD -> 0..3
  final List<WeeklyVolumePoint> weeklyVolumes;
  final List<ExercisePersonalRecord> personalRecords;
  final List<UnifiedWorkoutEntry> timeline;
  final List<BodyCheckinModel> checkins;
  final List<CoachRecordNoteModel> coachNotes;
  final List<AthleticInsight> insights;
  final BodyCheckinModel? activePainAlert;
  final CoachRiskLevel coachRiskLevel;
  final int? daysSinceLastWorkout;
  final double? latestWeightKg;
  final double? weightDeltaKg;
  final double? bmi;
  final double? avgSleepHours7d;
  final double? avgWaterLiters7d;
  final double? avgEnergy7d;
  final double mealCompliancePct;
  final double todayScannedCalories;
  final List<FoodScanResult> recentFoodScans;

  const AthleticRecordSummary({
    required this.traineeId,
    required this.traineeName,
    required this.athleticScore,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.totalWorkoutsLogged,
    required this.workoutsLast7Days,
    required this.totalPersonalRecords,
    required this.monthlyVolumeKg,
    required this.volumeTrendPct,
    required this.heatmapCounts,
    required this.weeklyVolumes,
    required this.personalRecords,
    required this.timeline,
    required this.checkins,
    required this.coachNotes,
    required this.insights,
    required this.activePainAlert,
    required this.coachRiskLevel,
    required this.daysSinceLastWorkout,
    required this.latestWeightKg,
    required this.weightDeltaKg,
    required this.bmi,
    required this.avgSleepHours7d,
    required this.avgWaterLiters7d,
    required this.avgEnergy7d,
    required this.mealCompliancePct,
    required this.todayScannedCalories,
    this.recentFoodScans = const [],
  });

  String get scoreGradeLabelAr {
    if (athleticScore >= 85) {
      return safeTr('record.tierPro', fallback: 'أداء احترافي 🔥');
    }
    if (athleticScore >= 70) {
      return safeTr('record.tierStrong', fallback: 'مستوى قوي 💪');
    }
    if (athleticScore >= 50) {
      return safeTr('record.tierGood', fallback: 'تقدّم جيّد ⚡');
    }
    return safeTr('record.tierStart', fallback: 'بداية الطريق 🎯');
  }
}
