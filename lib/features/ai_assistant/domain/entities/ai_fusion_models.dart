// Pure Dart domain models for Team-AR x KORVIA AI 2.5 Super-Fusion:
// - Mandatory Evidence Envelope (verifiable SQL proof & limitations)
// - Active-Workout Exercise Explainer
// - Coach-First Structured Change Requests
// - Hybrid Coach DNA Rules (Manual + Auto-Extracted from >=3 Coach Edits)
// - 60-Second Weekly Friday Triage Cards

class AiEvidenceEnvelopeData {
  final int periodDays;
  final int dataPointsCount;
  final List<String> metricsUsed;
  final String confidence;
  final String limitations;
  final bool isInsufficientData;
  final int workouts7d;
  final int mealsLogged7d;

  const AiEvidenceEnvelopeData({
    required this.periodDays,
    required this.dataPointsCount,
    this.metricsUsed = const [],
    this.confidence = 'medium',
    this.limitations = '',
    this.isInsufficientData = false,
    this.workouts7d = 0,
    this.mealsLogged7d = 0,
  });

  String get confidenceLabelAr => switch (confidence.toLowerCase()) {
        'high' => 'دليل قوي',
        'low' => 'بيانات محدودة',
        _ => 'دليل متوسط',
      };

  factory AiEvidenceEnvelopeData.fromJson(Map<String, Object?> json) =>
      AiEvidenceEnvelopeData(
        periodDays: (json['period_days'] as num?)?.toInt() ?? 28,
        dataPointsCount: (json['data_points_count'] as num?)?.toInt() ?? 0,
        metricsUsed: json['metrics_used'] is List
            ? (json['metrics_used'] as List).map((e) => e.toString()).toList()
            : const [],
        confidence: json['confidence']?.toString() ?? 'medium',
        limitations: json['limitations']?.toString() ?? '',
        isInsufficientData: json['is_insufficient_data'] == true,
        workouts7d: (json['workouts_7d'] as num?)?.toInt() ?? 0,
        mealsLogged7d: (json['meals_logged_7d'] as num?)?.toInt() ?? 0,
      );
}

class AiExerciseExplanationData {
  final String explanationAr;
  final List<String> stepsAr;
  final String coachNoteSimplifiedAr;
  final bool blockedSafety;

  const AiExerciseExplanationData({
    required this.explanationAr,
    required this.stepsAr,
    required this.coachNoteSimplifiedAr,
    this.blockedSafety = false,
  });

  factory AiExerciseExplanationData.fromJson(Map<String, Object?> json) =>
      AiExerciseExplanationData(
        explanationAr: json['explanation_ar']?.toString() ?? '',
        stepsAr: json['steps_ar'] is List
            ? (json['steps_ar'] as List).map((e) => e.toString()).toList()
            : const [],
        coachNoteSimplifiedAr:
            json['coach_note_simplified_ar']?.toString() ?? '',
        blockedSafety: json['blocked_safety'] == true,
      );
}

class AiChangeRequestItem {
  final String id;
  final String traineeId;
  final String traineeName;
  final String requestType;
  final String title;
  final String details;
  final String status;

  const AiChangeRequestItem({
    required this.id,
    required this.traineeId,
    required this.traineeName,
    required this.requestType,
    required this.title,
    required this.details,
    this.status = 'pending',
  });

  factory AiChangeRequestItem.fromJson(Map<String, Object?> json) =>
      AiChangeRequestItem(
        id: json['id']?.toString() ?? '',
        traineeId: json['trainee_id']?.toString() ?? '',
        traineeName: json['trainee_name']?.toString() ?? 'متدرب',
        requestType: json['request_type']?.toString() ?? 'plan_adjustment',
        title: json['title']?.toString() ?? '',
        details: json['details']?.toString() ?? '',
        status: json['status']?.toString() ?? 'pending',
      );
}

class AiCoachDnaRuleItem {
  final String id;
  final String category;
  final String ruleText;
  final String source;
  final int evidenceCount;
  final String status;

  const AiCoachDnaRuleItem({
    required this.id,
    required this.category,
    required this.ruleText,
    this.source = 'manual',
    this.evidenceCount = 1,
    this.status = 'active',
  });

  bool get isAutoProposed =>
      source == 'auto_extracted' && status == 'proposed';

  factory AiCoachDnaRuleItem.fromJson(Map<String, Object?> json) =>
      AiCoachDnaRuleItem(
        id: json['id']?.toString() ?? '',
        category: json['category']?.toString() ?? 'general',
        ruleText: json['rule_text']?.toString() ?? '',
        source: json['source']?.toString() ?? 'manual',
        evidenceCount: (json['evidence_count'] as num?)?.toInt() ?? 1,
        status: json['status']?.toString() ?? 'active',
      );
}

class AiFridayTriageCardData {
  final String traineeId;
  final String traineeName;
  final int adherencePct;
  final int daysInactive;
  final String levelLabel;
  final String focusArea;
  final int scannedMeals7d;
  final int offPlanMeals7d;
  final AiEvidenceEnvelopeData? evidence;
  final List<AiChangeRequestItem> pendingRequests;
  final String draftCoachMessage;

  const AiFridayTriageCardData({
    required this.traineeId,
    required this.traineeName,
    required this.adherencePct,
    required this.daysInactive,
    required this.levelLabel,
    required this.focusArea,
    this.scannedMeals7d = 0,
    this.offPlanMeals7d = 0,
    this.evidence,
    this.pendingRequests = const [],
    required this.draftCoachMessage,
  });

  factory AiFridayTriageCardData.fromJson(Map<String, Object?> json) {
    final ev = json['evidence'];
    final reqs = json['pending_requests'];
    return AiFridayTriageCardData(
      traineeId: json['trainee_id']?.toString() ?? '',
      traineeName: json['trainee_name']?.toString() ?? 'متدرب',
      adherencePct: (json['adherence_pct'] as num?)?.toInt() ?? 0,
      daysInactive: (json['days_inactive'] as num?)?.toInt() ?? 0,
      levelLabel: json['level_label']?.toString() ?? 'متوسط',
      focusArea: json['focus_area']?.toString() ?? '',
      scannedMeals7d: (json['scanned_meals_7d'] as num?)?.toInt() ?? 0,
      offPlanMeals7d: (json['off_plan_meals_7d'] as num?)?.toInt() ?? 0,
      evidence: ev is Map
          ? AiEvidenceEnvelopeData.fromJson(Map<String, Object?>.from(ev))
          : null,
      pendingRequests: reqs is List
          ? reqs
              .whereType<Map>()
              .map(
                (r) => AiChangeRequestItem.fromJson(
                  Map<String, Object?>.from(r),
                ),
              )
              .toList()
          : const [],
      draftCoachMessage: json['draft_coach_message']?.toString() ?? '',
    );
  }
}
