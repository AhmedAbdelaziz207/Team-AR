// Pure Dart domain models for all 17 Team-AR AI Assistant features.
// Zero Flutter imports, zero mutable fields, strict typing.
import 'package:team_ar/features/ai_assistant/domain/entities/ai_fusion_models.dart';

/// Deterministic functional result wrapper avoiding unchecked exception bubbling.
sealed class AiResult<T> {
  const AiResult();
}

final class AiSuccess<T> extends AiResult<T> {
  final T data;
  const AiSuccess(this.data);
}

final class AiFailure<T> extends AiResult<T> {
  final String message;
  final String code;
  final bool isDisabled;

  const AiFailure({
    required this.message,
    this.code = 'error',
    this.isDisabled = false,
  });
}

enum AiReplyTone {
  auto('auto', 'تلقائي'),
  encouraging('encouraging', 'مشجّع'),
  direct('direct', 'مباشر'),
  technical('technical', 'فني');

  final String key;
  final String labelAr;
  const AiReplyTone(this.key, this.labelAr);
}

class AiReplySuggestionItem {
  final String tone;
  final String text;

  const AiReplySuggestionItem({required this.tone, required this.text});

  factory AiReplySuggestionItem.fromJson(Map<String, Object?> json) =>
      AiReplySuggestionItem(
        tone: json['tone']?.toString().trim() ?? 'رد',
        text: json['text']?.toString().trim() ?? '',
      );
}

class AiChatEntry {
  final String id;
  final bool isUser;
  final String text;
  final bool escalated;
  final bool blockedSafety;
  final String? sourceFaqId;
  final DateTime createdAt;

  const AiChatEntry({
    required this.id,
    required this.isUser,
    required this.text,
    this.escalated = false,
    this.blockedSafety = false,
    this.sourceFaqId,
    required this.createdAt,
  });
}

class AiFaqItem {
  final String id;
  final String coachId;
  final String question;
  final String answer;
  final List<String> keywords;

  const AiFaqItem({
    required this.id,
    required this.coachId,
    required this.question,
    required this.answer,
    this.keywords = const [],
  });

  factory AiFaqItem.fromJson(Map<String, Object?> json) => AiFaqItem(
        id: json['id']?.toString() ?? '',
        coachId: json['coach_id']?.toString() ?? '',
        question: json['question']?.toString() ?? '',
        answer: json['answer']?.toString() ?? '',
        keywords: json['keywords'] is List
            ? (json['keywords'] as List).map((e) => e.toString()).toList()
            : const [],
      );
}

class AiTraineeStatusData {
  final String traineeId;
  final String traineeName;
  final String levelLabel;
  final int adherencePct;
  final int completedWorkouts;
  final int plannedWorkouts;
  final int daysInactive;
  final String focusArea;
  final String definitionNote;
  final String periodLabel;
  final AiEvidenceEnvelopeData? evidence;

  const AiTraineeStatusData({
    required this.traineeId,
    required this.traineeName,
    required this.levelLabel,
    required this.adherencePct,
    required this.completedWorkouts,
    required this.plannedWorkouts,
    required this.daysInactive,
    required this.focusArea,
    required this.definitionNote,
    required this.periodLabel,
    this.evidence,
  });

  factory AiTraineeStatusData.fromJson(Map<String, Object?> json) =>
      AiTraineeStatusData(
        traineeId: json['trainee_id']?.toString() ?? '',
        traineeName: json['trainee_name']?.toString() ?? '',
        levelLabel: json['level_label']?.toString() ?? 'متوسط',
        adherencePct: (json['adherence_pct'] as num?)?.toInt() ?? 0,
        completedWorkouts: (json['completed_workouts'] as num?)?.toInt() ?? 0,
        plannedWorkouts: (json['planned_workouts'] as num?)?.toInt() ?? 16,
        daysInactive: (json['days_inactive'] as num?)?.toInt() ?? 0,
        focusArea: json['focus_area']?.toString() ?? '',
        definitionNote: json['definition_note']?.toString() ??
            'الالتزام = تمارين مكتملة ÷ مخططة في آخر 4 أسابيع',
        periodLabel: json['period_label']?.toString() ?? 'آخر 4 أسابيع',
        evidence: json['evidence'] is Map
            ? AiEvidenceEnvelopeData.fromJson(
                Map<String, Object?>.from(json['evidence'] as Map),
              )
            : null,
      );
}

class AiPriorityAlertItem {
  final String traineeId;
  final String traineeName;
  final String severity;
  final int daysInactive;
  final String reason;
  final AiEvidenceEnvelopeData? evidence;

  const AiPriorityAlertItem({
    required this.traineeId,
    required this.traineeName,
    required this.severity,
    required this.daysInactive,
    required this.reason,
    this.evidence,
  });

  bool get isHigh => severity == 'high';

  factory AiPriorityAlertItem.fromJson(Map<String, Object?> json) =>
      AiPriorityAlertItem(
        traineeId: json['trainee_id']?.toString() ?? '',
        traineeName: json['trainee_name']?.toString() ?? '',
        severity: json['severity']?.toString() ?? 'medium',
        daysInactive: (json['days_inactive'] as num?)?.toInt() ?? 0,
        reason: json['reason']?.toString() ?? '',
        evidence: json['evidence'] is Map
            ? AiEvidenceEnvelopeData.fromJson(
                Map<String, Object?>.from(json['evidence'] as Map),
              )
            : null,
      );
}

class AiWeeklySummaryData {
  final String weekStart;
  final int avgAdherencePct;
  final int totalTrainees;
  final List<String> progressed;
  final List<String> stalled;
  final String summaryText;

  const AiWeeklySummaryData({
    required this.weekStart,
    required this.avgAdherencePct,
    required this.totalTrainees,
    required this.progressed,
    required this.stalled,
    required this.summaryText,
  });

  factory AiWeeklySummaryData.fromJson(Map<String, Object?> json) =>
      AiWeeklySummaryData(
        weekStart: json['week_start']?.toString() ?? '',
        avgAdherencePct: (json['avg_adherence_pct'] as num?)?.toInt() ?? 0,
        totalTrainees: (json['total_trainees'] as num?)?.toInt() ?? 0,
        progressed: json['progressed'] is List
            ? (json['progressed'] as List).map((e) => e.toString()).toList()
            : const [],
        stalled: json['stalled'] is List
            ? (json['stalled'] as List).map((e) => e.toString()).toList()
            : const [],
        summaryText: json['summary_text']?.toString() ?? '',
      );
}

class AiWeekComparisonData {
  final bool hasEnoughData;
  final String message;
  final int currentWorkouts;
  final int previousWorkouts;
  final int currentMeals;
  final int previousMeals;
  final String insightLine;
  final AiEvidenceEnvelopeData? evidence;

  const AiWeekComparisonData({
    required this.hasEnoughData,
    required this.message,
    required this.currentWorkouts,
    required this.previousWorkouts,
    required this.currentMeals,
    required this.previousMeals,
    required this.insightLine,
    this.evidence,
  });

  factory AiWeekComparisonData.fromJson(Map<String, Object?> json) =>
      AiWeekComparisonData(
        hasEnoughData: json['has_enough_data'] == true,
        message: json['message']?.toString() ?? '',
        currentWorkouts: (json['current_workouts'] as num?)?.toInt() ?? 0,
        previousWorkouts: (json['previous_workouts'] as num?)?.toInt() ?? 0,
        currentMeals: (json['current_meals'] as num?)?.toInt() ?? 0,
        previousMeals: (json['previous_meals'] as num?)?.toInt() ?? 0,
        insightLine: json['insight_line']?.toString() ?? '',
        evidence: json['evidence'] is Map
            ? AiEvidenceEnvelopeData.fromJson(
                Map<String, Object?>.from(json['evidence'] as Map),
              )
            : null,
      );
}

class AiMetricResultData {
  final String tool;
  final String value;
  final String labelAr;
  final String source;
  final String period;

  const AiMetricResultData({
    required this.tool,
    required this.value,
    required this.labelAr,
    required this.source,
    required this.period,
  });

  factory AiMetricResultData.fromJson(Map<String, Object?> json) =>
      AiMetricResultData(
        tool: json['tool']?.toString() ?? '',
        value: json['value']?.toString() ?? '0',
        labelAr: json['label_ar']?.toString() ?? '',
        source: json['source']?.toString() ?? '',
        period: json['period']?.toString() ?? '',
      );
}

class AiTraineeLookupMatch {
  final String id;
  final String name;

  const AiTraineeLookupMatch({required this.id, required this.name});

  factory AiTraineeLookupMatch.fromJson(Map<String, Object?> json) =>
      AiTraineeLookupMatch(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
      );
}
