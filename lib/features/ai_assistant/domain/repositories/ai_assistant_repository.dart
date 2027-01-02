import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';

/// Abstract contract (DIP) for all 17 Team-AR AI Assistant features.
/// UI and Cubits depend strictly on this interface, never on raw clients.
abstract interface class AiAssistantRepository {
  Future<AiResult<AiFeatureFlagsSnapshot>> fetchRemoteConfig({
    required String userId,
    required String platform,
  });

  Future<AiResult<List<AiReplySuggestionItem>>> suggestReplies({
    required String coachId,
    required String traineeId,
    required AiReplyTone tone,
    required Map<String, Object?> traineeContext,
    required List<Map<String, String>> conversation,
  });

  Future<AiResult<AiChatEntry>> sendChat({
    required String userId,
    required String coachId,
    required String message,
    required String mode,
    Map<String, Object?> context = const {},
  });

  Future<AiResult<List<AiFaqItem>>> listFaqs({required String coachId});

  Future<AiResult<AiFaqItem>> upsertFaq({
    String? id,
    required String coachId,
    required String question,
    required String answer,
    List<String> keywords = const [],
  });

  Future<AiResult<bool>> deleteFaq({
    required String id,
    required String coachId,
  });

  Future<AiResult<AiTraineeStatusData>> getTraineeStatus({
    required String userId,
    required String traineeId,
    required String traineeName,
  });

  Future<AiResult<List<AiPriorityAlertItem>>> getPriorityAlerts({
    required String userId,
    required List<Map<String, String>> trainees,
  });

  Future<AiResult<AiWeeklySummaryData>> getWeeklySummary({
    required String userId,
    required List<Map<String, String>> trainees,
    String? traineeId,
  });

  Future<AiResult<AiWeekComparisonData>> compareWeeks({
    required String userId,
    required String traineeId,
  });

  Future<AiResult<AiWorkoutPlanDraft>> generateWorkoutPlan({
    required String userId,
    required String goal,
    required int daysPerWeek,
    required String level,
    required List<String> equipment,
  });

  Future<AiResult<AiCopilotTurnResult>> sendCopilotTurn({
    required String userId,
    required String coachId,
    required bool isCoach,
    required String displayName,
    required String message,
    required List<Map<String, String>> history,
    AiTraineeProfileSummary? focusTrainee,
    List<AiTraineeProfileSummary> trainees = const [],
    Map<String, Object?> coachStats = const {},
    bool faqMode = false,
  });

  Future<AiResult<AiNutritionPlanDraft>> generateNutritionPlan({
    required String userId,
    required String goal,
    required double weightKg,
    int? heightCm,
    int? age,
    String? gender,
    int? trainingDays,
    int? mealsCount,
    String? foodSystem,
    required List<String> restrictions,
  });

  Future<AiResult<AiActivePlansContext>> getActivePlans({
    required String coachId,
    required String traineeId,
  });

  Future<AiResult<AiPlanDiffRevision>> commitWorkoutDraft({
    required String coachId,
    required String traineeId,
    required AiWorkoutPlanDraft draft,
  });

  Future<AiResult<AiPlanDiffRevision>> commitNutritionDraft({
    required String coachId,
    required String traineeId,
    required AiNutritionPlanDraft draft,
  });

  Future<AiResult<AiPlanDiffRevision>> previewPlanEdit({
    required String coachId,
    required String traineeId,
    required String planId,
    required String planType,
    required Map<String, Object?> currentPlan,
    required Map<String, Object?> proposedPlan,
    required String summaryAr,
  });

  Future<AiResult<AiPlanDiffRevision>> applyPlanRevision({
    required String coachId,
    required AiPlanDiffRevision revision,
  });

  Future<AiResult<AiPlanDiffRevision>> undoPlanRevision({
    required String coachId,
    required AiPlanDiffRevision revision,
  });

  Future<AiResult<List<AiCatalogExercise>>> getExerciseAlternatives({
    required String userId,
    required String exerciseName,
    required String primaryMuscle,
    required List<String> availableEquipment,
  });

  Future<AiResult<AiMetricResultData>> askMetrics({
    required String userId,
    required String question,
    required Map<String, Object?> coachStats,
  });

  Future<AiResult<List<AiTraineeLookupMatch>>> lookupTraineeByName({
    required String userId,
    required String query,
    required List<Map<String, String>> trainees,
  });

  Future<AiResult<AiVoiceIntentResponse>> parseVoiceIntent({
    required String coachId,
    required String traineeId,
    required String planId,
    required String transcript,
    required Map<String, Object?> currentPlan,
  });

  Future<AiResult<bool>> scheduleReminder({
    required String coachId,
    required String traineeId,
    required AiReminderType type,
    required String title,
    required String body,
    required DateTime scheduledFor,
  });

  Future<void> submitFeedback({
    required String userId,
    required String featureFlag,
    required String rating,
    String? requestRef,
    String? reason,
  });
}
