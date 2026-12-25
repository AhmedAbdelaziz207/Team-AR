import 'dart:math' as math;

import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';

/// Computes Athletic Score (0-100), Coach Risk Level, and actionable Arabic insights.
class AthleticInsightsGenerator {
  static int computeAthleticScore({
    required int workoutsLast7Days,
    required int currentStreakDays,
    required double mealCompliancePct,
    required int checkinsLast7Days,
    required double? avgSleepHours7d,
    required double? avgWaterLiters7d,
    required bool hasPainAlert,
  }) {
    final workoutPts = ((math.min(workoutsLast7Days, 4) / 4.0) * 35).round();
    final streakPts = ((math.min(currentStreakDays, 7) / 7.0) * 15).round();
    final mealPts = ((mealCompliancePct / 100.0) * 25).round();

    int recoveryPts = checkinsLast7Days == 0
        ? 0
        : math.min(checkinsLast7Days, 4) * 2 + 2;
    if (avgSleepHours7d != null) {
      recoveryPts += avgSleepHours7d >= 7.0
          ? 8
          : avgSleepHours7d >= 6.0
              ? 5
              : 2;
    }
    if (avgWaterLiters7d != null) {
      recoveryPts += avgWaterLiters7d >= 2.5
          ? 7
          : avgWaterLiters7d >= 1.5
              ? 4
              : 2;
    }
    recoveryPts = recoveryPts.clamp(0, 25);

    int total = workoutPts + streakPts + mealPts + recoveryPts;
    if (hasPainAlert) total -= 10;
    return total.clamp(0, 100);
  }

  static CoachRiskLevel evaluateCoachRisk({
    required BodyCheckinModel? activePainAlert,
    required int? daysSinceLastWorkout,
    required int totalWorkoutsLogged,
    required int athleticScore,
    required double? avgSleepHours7d,
    required double mealCompliancePct,
  }) {
    if (activePainAlert != null ||
        (daysSinceLastWorkout != null && daysSinceLastWorkout >= 7) ||
        (totalWorkoutsLogged > 0 && athleticScore < 35)) {
      return CoachRiskLevel.urgentAlert;
    }
    if ((daysSinceLastWorkout != null && daysSinceLastWorkout >= 4) ||
        (avgSleepHours7d != null && avgSleepHours7d < 6.0) ||
        (mealCompliancePct > 0 && mealCompliancePct < 55)) {
      return CoachRiskLevel.needsAttention;
    }
    return CoachRiskLevel.onTrack;
  }

  static List<AthleticInsight> generateInsights({
    required String? goal,
    required List<UnifiedWorkoutEntry> timeline,
    required List<ExercisePersonalRecord> personalRecords,
    required BodyCheckinModel? activePainAlert,
    required int? daysSinceLastWorkout,
    required int currentStreakDays,
    required double? volumeTrendPct,
    required double? avgSleepHours7d,
    required double? avgWaterLiters7d,
    required double? weightDeltaKg,
    required double mealCompliancePct,
  }) {
    final List<AthleticInsight> list = [];

    if (activePainAlert != null) {
      final note = activePainAlert.painNote?.trim();
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightPainTitle',
            fallback: 'تنبيه إصابة أو إجهاد',
          ),
          body: (note != null && note.isNotEmpty)
              ? safeTr(
                  'record.insightPainWithNote',
                  fallback:
                      'تم تسجيل شكوى ألم: "$note" — يُنصح بتخفيف الحمل على المفصل ومراجعة الكابتن.',
                  args: [note],
                )
              : safeTr(
                  'record.insightPainGeneric',
                  fallback:
                      'سجّل المتدرب وجود ألم في آخر فحص — يفضّل تعديل شدة التمرين مؤقتاً.',
                ),
          severity: InsightSeverity.alert,
        ),
      );
    }

    if (daysSinceLastWorkout != null && daysSinceLastWorkout >= 5) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightGapTitle',
            fallback: 'انقطاع عن تسجيل التمارين',
          ),
          body: safeTr(
            'record.insightGapBody',
            fallback:
                'آخر تمرين مسجّل كان منذ $daysSinceLastWorkout أيام. متابعة سريعة ترفع الالتزام فوراً.',
            args: ['$daysSinceLastWorkout'],
          ),
          severity: InsightSeverity.warning,
          forCoachOnly: true,
        ),
      );
    }

    if (volumeTrendPct != null && volumeTrendPct >= 8.0) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightVolUpTitle',
            fallback: 'تطوّر تصاعدي في الأوزان 📈',
          ),
          body: safeTr(
            'record.insightVolUpBody',
            fallback:
                'إجمالي الحمل الأسبوعي ارتفع بنسبة ${volumeTrendPct.toStringAsFixed(0)}% مقارنة بالأسبوع السابق.',
            args: [volumeTrendPct.toStringAsFixed(0)],
          ),
          severity: InsightSeverity.positive,
        ),
      );
    } else if (volumeTrendPct != null && volumeTrendPct <= -20.0) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightVolDownTitle',
            fallback: 'انخفاض الحجم التدريبي',
          ),
          body: safeTr(
            'record.insightVolDownBody',
            fallback:
                'الحجم الأسبوعي أقل بـ ${volumeTrendPct.abs().toStringAsFixed(0)}% من الأسبوع الماضي — تأكد من الاستشفاء أو ضبط الأيام.',
            args: [volumeTrendPct.abs().toStringAsFixed(0)],
          ),
          severity: InsightSeverity.info,
        ),
      );
    }

    if (currentStreakDays >= 4) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightStreakTitle',
            fallback: 'سلسلة التزام ممتازة 🔥',
          ),
          body: safeTr(
            'record.insightStreakBody',
            fallback:
                'استمرارية رائعة لـ $currentStreakDays أيام متتالية من النشاط الرياضي والقياسات.',
            args: ['$currentStreakDays'],
          ),
          severity: InsightSeverity.positive,
        ),
      );
    }

    if (avgSleepHours7d != null && avgSleepHours7d < 6.0) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightSleepTitle',
            fallback: 'انتبه لجودة النوم 😴',
          ),
          body: safeTr(
            'record.insightSleepBody',
            fallback:
                'متوسط النوم آخر 7 أيام (${avgSleepHours7d.toStringAsFixed(1)} س) أقل من المثالي — الاستشفاء العضلي يتأثر.',
            args: [avgSleepHours7d.toStringAsFixed(1)],
          ),
          severity: InsightSeverity.warning,
        ),
      );
    }

    if (avgWaterLiters7d != null && avgWaterLiters7d < 2.0) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightWaterTitle',
            fallback: 'تذكير شرب المياه 💧',
          ),
          body: safeTr(
            'record.insightWaterBody',
            fallback:
                'متوسط شرب المياه (${avgWaterLiters7d.toStringAsFixed(1)} لتر) منخفض نسبياً؛ ارفع الكمية لتحسين الأداء.',
            args: [avgWaterLiters7d.toStringAsFixed(1)],
          ),
          severity: InsightSeverity.info,
        ),
      );
    }

    if (weightDeltaKg != null && weightDeltaKg.abs() >= 0.4) {
      final dir = weightDeltaKg < 0
          ? safeTr('record.insightWeightDirDown', fallback: 'انخفاض')
          : safeTr('record.insightWeightDirUp', fallback: 'زيادة');
      final goalSuffix = (goal != null && goal.isNotEmpty)
          ? safeTr(
              'record.insightGoalSuffix',
              fallback: ' (الهدف: $goal)',
              args: [goal],
            )
          : '';
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightWeightTitle',
            fallback: 'حركة وزن الجسم ⚖️',
          ),
          body: safeTr(
            'record.insightWeightBody',
            fallback:
                '$dir بمقدار ${weightDeltaKg.abs().toStringAsFixed(1)} كجم عبر قياسات السجل$goalSuffix.',
            args: [dir, weightDeltaKg.abs().toStringAsFixed(1), goalSuffix],
          ),
          severity: InsightSeverity.info,
        ),
      );
    }

    if (timeline.isNotEmpty && personalRecords.isNotEmpty && list.length < 3) {
      final topPr = personalRecords.first;
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightPrTitle',
            fallback: 'أقوى رقم قياسي مسجّل 🏆',
          ),
          body: safeTr(
            'record.insightPrBody',
            fallback:
                '${topPr.exerciseName}: ${topPr.maxWeightKg.toStringAsFixed(1)} كجم × ${topPr.bestRepsAtMaxWeight} عدات (1RM تقديري ${topPr.estimated1RmKg.toStringAsFixed(0)} كجم).',
            args: [
              topPr.exerciseName,
              topPr.maxWeightKg.toStringAsFixed(1),
              '${topPr.bestRepsAtMaxWeight}',
              topPr.estimated1RmKg.toStringAsFixed(0),
            ],
          ),
          severity: InsightSeverity.positive,
        ),
      );
    }

    if (mealCompliancePct >= 75 && list.length < 4) {
      list.add(
        AthleticInsight(
          title: safeTr(
            'record.insightDietTitle',
            fallback: 'انضباط غذائي قوي 🥗',
          ),
          body: safeTr(
            'record.insightDietBody',
            fallback:
                'نسبة الالتزام بالوجبات هذا الأسبوع ${mealCompliancePct.toStringAsFixed(0)}%.',
            args: [mealCompliancePct.toStringAsFixed(0)],
          ),
          severity: InsightSeverity.positive,
        ),
      );
    }

    return list;
  }
}
