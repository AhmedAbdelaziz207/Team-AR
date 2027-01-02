import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';

/// Immutable, strictly typed trainee snapshot fed to the Copilot backend.
/// Replaces the old `{id, name}` blind payload so plans, nutrition math,
/// and coaching advice use real body/injury/allergy/goal data.
class AiTraineeProfileSummary {
  final String id;
  final String name;
  final String? goal;
  final double? weightKg;
  final int? heightCm;
  final int? age;
  final String? gender;
  final int? trainingDays;
  final int? mealsCount;
  final String? foodSystem;
  final String? pains;
  final String? allergies;
  final String? budget;
  final int? remindDays;
  final int? newPrice;
  final DateTime? startPackage;

  const AiTraineeProfileSummary({
    required this.id,
    required this.name,
    this.goal,
    this.weightKg,
    this.heightCm,
    this.age,
    this.gender,
    this.trainingDays,
    this.mealsCount,
    this.foodSystem,
    this.pains,
    this.allergies,
    this.budget,
    this.remindDays,
    this.newPrice,
    this.startPackage,
  });

  bool get hasCompleteNutritionProfile =>
      (weightKg ?? 0) >= 35 && (heightCm ?? 0) >= 120 && (age ?? 0) >= 14;

  String get shortMeta {
    final parts = <String>[];
    if ((weightKg ?? 0) > 0) parts.add('${weightKg!.round()} كجم');
    if (goal != null && goal!.trim().isNotEmpty) parts.add(goal!.trim());
    if ((trainingDays ?? 0) > 0) parts.add('$trainingDays أيام');
    return parts.isEmpty ? 'ملف بدون تفاصيل كاملة' : parts.join(' · ');
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        if (goal != null && goal!.trim().isNotEmpty) 'goal': goal!.trim(),
        if (weightKg != null && weightKg! > 0) 'weight_kg': weightKg,
        if (heightCm != null && heightCm! > 0) 'height_cm': heightCm,
        if (age != null && age! > 0) 'age': age,
        if (gender != null && gender!.trim().isNotEmpty) 'gender': gender!.trim(),
        if (trainingDays != null && trainingDays! > 0)
          'training_days': trainingDays,
        if (mealsCount != null && mealsCount! > 0) 'meals_count': mealsCount,
        if (foodSystem != null && foodSystem!.trim().isNotEmpty)
          'food_system': foodSystem!.trim(),
        if (pains != null && pains!.trim().isNotEmpty) 'pains': pains!.trim(),
        if (allergies != null && allergies!.trim().isNotEmpty)
          'allergies': allergies!.trim(),
        if (budget != null && budget!.trim().isNotEmpty) 'budget': budget!.trim(),
        if (remindDays != null) 'remind_days': remindDays,
      };

  factory AiTraineeProfileSummary.fromModel(TraineeModel m) {
    final cleanName = (m.name?.trim().isNotEmpty == true
            ? m.name!
            : (m.userName ?? ''))
        .trim();
    return AiTraineeProfileSummary(
      id: (m.id ?? '').trim(),
      name: cleanName.isEmpty ? 'متدرب' : cleanName,
      goal: m.aimOfJoin?.trim(),
      weightKg: (m.weight != null && m.weight! > 0) ? m.weight!.toDouble() : null,
      heightCm: (m.long != null && m.long! > 0) ? m.long : null,
      age: (m.age != null && m.age! > 0) ? m.age : null,
      gender: m.gender?.trim(),
      trainingDays:
          (m.numberOfDays != null && m.numberOfDays! > 0) ? m.numberOfDays : null,
      mealsCount:
          (m.numberOfMeals != null && m.numberOfMeals! > 0) ? m.numberOfMeals : null,
      foodSystem: m.foodSystem?.trim(),
      pains: m.anyPains?.trim(),
      allergies: m.allergyOfFood?.trim(),
      budget: m.abilityOfSystemMoney?.trim(),
      remindDays: m.remindDays,
      newPrice: m.newPrice,
      startPackage: m.startPackage,
    );
  }

  factory AiTraineeProfileSummary.fromBriefMap(Map<String, String> m) =>
      AiTraineeProfileSummary(
        id: (m['id'] ?? '').trim(),
        name: (m['name'] ?? 'متدرب').trim(),
        goal: m['goal']?.trim(),
        weightKg: double.tryParse(m['weight_kg'] ?? ''),
        heightCm: int.tryParse(m['height_cm'] ?? ''),
        age: int.tryParse(m['age'] ?? ''),
        trainingDays: int.tryParse(m['training_days'] ?? ''),
        allergies: m['allergies']?.trim(),
        pains: m['pains']?.trim(),
      );

  factory AiTraineeProfileSummary.fromJson(Map<String, Object?> json) =>
      AiTraineeProfileSummary(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'متدرب',
        goal: json['goal']?.toString(),
        weightKg: (json['weight_kg'] as num?)?.toDouble(),
        heightCm: (json['height_cm'] as num?)?.toInt(),
        age: (json['age'] as num?)?.toInt(),
        gender: json['gender']?.toString(),
        trainingDays: (json['training_days'] as num?)?.toInt(),
        mealsCount: (json['meals_count'] as num?)?.toInt(),
        foodSystem: json['food_system']?.toString(),
        pains: json['pains']?.toString(),
        allergies: json['allergies']?.toString(),
        budget: json['budget']?.toString(),
        remindDays: (json['remind_days'] as num?)?.toInt(),
      );
}

/// Discriminated interactive cards rendered directly inside the chat timeline.
sealed class AiCopilotInlineCard {
  const AiCopilotInlineCard();
}

final class CopilotAlertsCard extends AiCopilotInlineCard {
  final List<AiPriorityAlertItem> alerts;
  const CopilotAlertsCard(this.alerts);
}

final class CopilotWeeklySummaryCard extends AiCopilotInlineCard {
  final AiWeeklySummaryData summary;
  const CopilotWeeklySummaryCard(this.summary);
}

final class CopilotMetricCard extends AiCopilotInlineCard {
  final AiMetricResultData metric;
  const CopilotMetricCard(this.metric);
}

final class CopilotTraineeStatusCard extends AiCopilotInlineCard {
  final AiTraineeStatusData status;
  final AiWeekComparisonData? comparison;
  const CopilotTraineeStatusCard({required this.status, this.comparison});
}

final class CopilotDisambiguateCard extends AiCopilotInlineCard {
  final List<AiTraineeLookupMatch> matches;
  const CopilotDisambiguateCard(this.matches);
}

final class CopilotWorkoutDraftCard extends AiCopilotInlineCard {
  final AiWorkoutPlanDraft draft;
  final String? traineeId;
  final String? traineeName;
  const CopilotWorkoutDraftCard({
    required this.draft,
    this.traineeId,
    this.traineeName,
  });
}

final class CopilotNutritionDraftCard extends AiCopilotInlineCard {
  final AiNutritionPlanDraft draft;
  final String calculationMethod;
  final String? traineeId;
  final String? traineeName;
  const CopilotNutritionDraftCard({
    required this.draft,
    required this.calculationMethod,
    this.traineeId,
    this.traineeName,
  });
}

final class CopilotMissingPlanInputsCard extends AiCopilotInlineCard {
  final String planType;
  final List<String> missingFields;
  const CopilotMissingPlanInputsCard({
    required this.planType,
    required this.missingFields,
  });
}

final class CopilotPlanDiffCard extends AiCopilotInlineCard {
  final AiPlanDiffRevision revision;
  const CopilotPlanDiffCard(this.revision);
}

final class CopilotReplySuggestionsCard extends AiCopilotInlineCard {
  final List<AiReplySuggestionItem> replies;
  const CopilotReplySuggestionsCard(this.replies);
}

final class CopilotAlternativesCard extends AiCopilotInlineCard {
  final List<AiCatalogExercise> alternatives;
  const CopilotAlternativesCard(this.alternatives);
}

class AiCopilotMessage {
  final String id;
  final bool isUser;
  final String text;
  final String intent;
  final bool blockedSafety;
  final bool isAcute;
  final bool escalated;
  final AiCopilotInlineCard? card;
  final DateTime createdAt;

  const AiCopilotMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.intent = 'chat',
    this.blockedSafety = false,
    this.isAcute = false,
    this.escalated = false,
    this.card,
    required this.createdAt,
  });

  AiCopilotMessage copyWith({AiCopilotInlineCard? card}) => AiCopilotMessage(
        id: id,
        isUser: isUser,
        text: text,
        intent: intent,
        blockedSafety: blockedSafety,
        isAcute: isAcute,
        escalated: escalated,
        card: card ?? this.card,
        createdAt: createdAt,
      );
}

/// Parses server `copilot/turn` JSON cleanly into typed message + card.
class AiCopilotTurnResult {
  final AiCopilotMessage message;
  final AiTraineeProfileSummary? selectedTrainee;

  const AiCopilotTurnResult({required this.message, this.selectedTrainee});

  factory AiCopilotTurnResult.fromJson(Map<String, Object?> json) {
    final cardType = json['card_type']?.toString() ?? 'none';
    final rawPayload = json['card_payload'];
    final payload = rawPayload is Map
        ? Map<String, Object?>.from(rawPayload)
        : const <String, Object?>{};
    final selJson = json['selected_trainee'];
    final selectedTrainee = selJson is Map
        ? AiTraineeProfileSummary.fromJson(Map<String, Object?>.from(selJson))
        : null;

    AiCopilotInlineCard? card;
    switch (cardType) {
      case 'alerts':
        final list = payload['alerts'] is List
            ? (payload['alerts'] as List)
                .whereType<Map>()
                .map(
                  (e) => AiPriorityAlertItem.fromJson(
                    Map<String, Object?>.from(e),
                  ),
                )
                .toList()
            : const <AiPriorityAlertItem>[];
        if (list.isNotEmpty) card = CopilotAlertsCard(list);
      case 'weekly_summary':
        card = CopilotWeeklySummaryCard(AiWeeklySummaryData.fromJson(payload));
      case 'metric':
        card = CopilotMetricCard(AiMetricResultData.fromJson(payload));
      case 'trainee_status':
        if (payload['status'] is Map) {
          final st = AiTraineeStatusData.fromJson(
            Map<String, Object?>.from(payload['status'] as Map),
          );
          final cmp = payload['comparison'] is Map
              ? AiWeekComparisonData.fromJson(
                  Map<String, Object?>.from(payload['comparison'] as Map),
                )
              : null;
          card = CopilotTraineeStatusCard(status: st, comparison: cmp);
        }
      case 'disambiguate':
        final list = payload['matches'] is List
            ? (payload['matches'] as List)
                .whereType<Map>()
                .map(
                  (e) => AiTraineeLookupMatch.fromJson(
                    Map<String, Object?>.from(e),
                  ),
                )
                .toList()
            : const <AiTraineeLookupMatch>[];
        if (list.isNotEmpty) card = CopilotDisambiguateCard(list);
      case 'workout_draft':
        card = CopilotWorkoutDraftCard(
          draft: AiWorkoutPlanDraft.fromJson(payload),
          traineeId: selectedTrainee?.id,
          traineeName: selectedTrainee?.name,
        );
      case 'nutrition_draft':
        card = CopilotNutritionDraftCard(
          draft: AiNutritionPlanDraft.fromJson(payload),
          calculationMethod:
              payload['calculation_method']?.toString() ?? 'weight_estimate',
          traineeId: selectedTrainee?.id,
          traineeName: selectedTrainee?.name,
        );
      case 'missing_plan_inputs':
        card = CopilotMissingPlanInputsCard(
          planType: payload['plan_type']?.toString() ?? 'nutrition',
          missingFields: payload['missing_fields'] is List
              ? (payload['missing_fields'] as List).map((e) => '$e').toList()
              : const [],
        );
      case 'plan_diff':
        card = CopilotPlanDiffCard(AiPlanDiffRevision.fromJson(payload));
      case 'reply_suggestions':
        final list = payload['replies'] is List
            ? (payload['replies'] as List)
                .whereType<Map>()
                .map(
                  (e) => AiReplySuggestionItem.fromJson(
                    Map<String, Object?>.from(e),
                  ),
                )
                .where((r) => r.text.isNotEmpty)
                .toList()
            : const <AiReplySuggestionItem>[];
        if (list.isNotEmpty) card = CopilotReplySuggestionsCard(list);
      case 'alternatives':
        final list = payload['alternatives'] is List
            ? (payload['alternatives'] as List)
                .whereType<Map>()
                .map(
                  (e) => AiCatalogExercise.fromJson(
                    Map<String, Object?>.from(e),
                  ),
                )
                .toList()
            : const <AiCatalogExercise>[];
        if (list.isNotEmpty) card = CopilotAlternativesCard(list);
      default:
        card = null;
    }

    return AiCopilotTurnResult(
      message: AiCopilotMessage(
        id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
        isUser: false,
        text: json['answer']?.toString().trim().isNotEmpty == true
            ? json['answer'].toString().trim()
            : 'مش قادر أساعد دلوقتي، جرّب تاني.',
        intent: json['intent']?.toString() ?? 'chat',
        blockedSafety: json['blocked_safety'] == true,
        isAcute: json['is_acute'] == true,
        escalated: json['escalated'] == true,
        card: card,
        createdAt: DateTime.now(),
      ),
      selectedTrainee: selectedTrainee,
    );
  }
}
