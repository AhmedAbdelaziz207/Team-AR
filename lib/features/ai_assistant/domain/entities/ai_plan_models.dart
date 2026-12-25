// Pure Dart domain models for plans, diffs, alternatives, voice intents, and reminders.

class AiCatalogExercise {
  final String id;
  final String nameAr;
  final String primaryMuscle;
  final String equipment;
  final int defaultSets;
  final String defaultReps;
  final int restSeconds;
  final String? reasonAr;

  const AiCatalogExercise({
    required this.id,
    required this.nameAr,
    required this.primaryMuscle,
    required this.equipment,
    this.defaultSets = 3,
    this.defaultReps = '10-12',
    this.restSeconds = 90,
    this.reasonAr,
  });

  factory AiCatalogExercise.fromJson(Map<String, Object?> json) =>
      AiCatalogExercise(
        id: json['id']?.toString() ?? '',
        nameAr: json['name_ar']?.toString() ?? json['name_en']?.toString() ?? '',
        primaryMuscle: json['primary_muscle']?.toString() ?? '',
        equipment: json['equipment']?.toString() ?? '',
        defaultSets: (json['default_sets'] as num?)?.toInt() ?? 3,
        defaultReps: json['default_reps']?.toString() ?? '10-12',
        restSeconds: (json['rest_seconds'] as num?)?.toInt() ?? 90,
        reasonAr: json['reason_ar']?.toString(),
      );
}

class AiWorkoutDayDraft {
  final String dayName;
  final List<AiCatalogExercise> exercises;

  const AiWorkoutDayDraft({required this.dayName, required this.exercises});

  factory AiWorkoutDayDraft.fromJson(Map<String, Object?> json) {
    final raw = json['exercises'];
    final items = raw is List
        ? raw
            .whereType<Map>()
            .map((e) => AiCatalogExercise.fromJson(Map<String, Object?>.from(e)))
            .toList()
        : const <AiCatalogExercise>[];
    return AiWorkoutDayDraft(
      dayName: json['day_name']?.toString() ?? 'يوم تمرين',
      exercises: items,
    );
  }
}

class AiWorkoutPlanDraft {
  final String status;
  final String title;
  final List<AiWorkoutDayDraft> days;

  const AiWorkoutPlanDraft({
    required this.status,
    required this.title,
    required this.days,
  });

  factory AiWorkoutPlanDraft.fromJson(Map<String, Object?> json) {
    final raw = json['days'];
    final parsed = raw is List
        ? raw
            .whereType<Map>()
            .map((e) => AiWorkoutDayDraft.fromJson(Map<String, Object?>.from(e)))
            .toList()
        : const <AiWorkoutDayDraft>[];
    return AiWorkoutPlanDraft(
      status: json['status']?.toString() ?? 'draft',
      title: json['title']?.toString() ?? 'مسودة خطة تمرين',
      days: parsed,
    );
  }
}

class AiNutritionMealDraft {
  final String title;
  final List<String> items;

  const AiNutritionMealDraft({required this.title, required this.items});

  factory AiNutritionMealDraft.fromJson(Map<String, Object?> json) =>
      AiNutritionMealDraft(
        title: json['title']?.toString() ?? 'وجبة',
        items: json['items'] is List
            ? (json['items'] as List).map((e) => e.toString()).toList()
            : const [],
      );
}

class AiNutritionPlanDraft {
  final String goal;
  final int targetCalories;
  final int targetProteinG;
  final int targetCarbsG;
  final int targetFatG;
  final String disclaimerAr;
  final List<AiNutritionMealDraft> meals;

  const AiNutritionPlanDraft({
    required this.goal,
    required this.targetCalories,
    required this.targetProteinG,
    required this.targetCarbsG,
    required this.targetFatG,
    required this.disclaimerAr,
    required this.meals,
  });

  factory AiNutritionPlanDraft.fromJson(Map<String, Object?> json) {
    final raw = json['meals'];
    return AiNutritionPlanDraft(
      goal: json['goal']?.toString() ?? '',
      targetCalories: (json['target_calories'] as num?)?.toInt() ?? 2000,
      targetProteinG: (json['target_protein_g'] as num?)?.toInt() ?? 140,
      targetCarbsG: (json['target_carbs_g'] as num?)?.toInt() ?? 200,
      targetFatG: (json['target_fat_g'] as num?)?.toInt() ?? 60,
      disclaimerAr: json['disclaimer_ar']?.toString() ??
          'الخطة دي اقتراح ومراجعتها مسؤولية الكابتن، ومش بديل عن استشارة مختص.',
      meals: raw is List
          ? raw
              .whereType<Map>()
              .map(
                (e) =>
                    AiNutritionMealDraft.fromJson(Map<String, Object?>.from(e)),
              )
              .toList()
          : const [],
    );
  }
}

class AiPlanDiffRevision {
  final String revisionId;
  final String planType;
  final String summaryAr;
  final Map<String, Object?> before;
  final Map<String, Object?> after;
  final String status;

  const AiPlanDiffRevision({
    required this.revisionId,
    required this.planType,
    required this.summaryAr,
    required this.before,
    required this.after,
    this.status = 'pending',
  });

  AiPlanDiffRevision copyWith({String? status}) => AiPlanDiffRevision(
        revisionId: revisionId,
        planType: planType,
        summaryAr: summaryAr,
        before: before,
        after: after,
        status: status ?? this.status,
      );

  factory AiPlanDiffRevision.fromJson(Map<String, Object?> json) =>
      AiPlanDiffRevision(
        revisionId: json['revision_id']?.toString() ?? '',
        planType: json['plan_type']?.toString() ?? 'workout',
        summaryAr: json['summary_ar']?.toString() ?? '',
        before: json['before'] is Map
            ? Map<String, Object?>.from(json['before'] as Map)
            : const {},
        after: json['after'] is Map
            ? Map<String, Object?>.from(json['after'] as Map)
            : const {},
        status: json['status']?.toString() ?? 'pending',
      );
}

class AiVoiceIntentResponse {
  final String intent;
  final String transcript;
  final String? clarificationQuestion;
  final AiPlanDiffRevision? revision;

  const AiVoiceIntentResponse({
    required this.intent,
    required this.transcript,
    this.clarificationQuestion,
    this.revision,
  });

  factory AiVoiceIntentResponse.fromJson(Map<String, Object?> json) {
    final rev = json['revision'];
    return AiVoiceIntentResponse(
      intent: json['intent']?.toString() ?? 'ambiguous',
      transcript: json['transcript']?.toString() ?? '',
      clarificationQuestion: json['clarification_question']?.toString(),
      revision: rev is Map
          ? AiPlanDiffRevision.fromJson(Map<String, Object?>.from(rev))
          : null,
    );
  }
}

enum AiReminderType {
  workout('workout', 'تذكير تمرين'),
  meal('meal', 'تذكير وجبة'),
  appointment('appointment', 'موعد مع الكابتن');

  final String key;
  final String labelAr;
  const AiReminderType(this.key, this.labelAr);
}
