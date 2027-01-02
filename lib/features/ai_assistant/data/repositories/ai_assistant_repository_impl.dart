import 'dart:developer';

import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/features/ai_assistant/data/datasources/ai_gateway_client.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

class AiAssistantRepositoryImpl implements AiAssistantRepository {
  final AiGatewayClient _client;
  final String _platform;

  AiAssistantRepositoryImpl(this._client, {required String platform})
      : _platform = platform;

  Future<AiResult<T>> _guard<T>(
    Future<T> Function() run, {
    String fallbackMsg = 'مش قادر أساعد دلوقتي، جرّب تاني',
  }) async {
    try {
      return AiSuccess(await run());
    } on AiGatewayException catch (e) {
      return AiFailure(
        message: e.message,
        code: e.code,
        isDisabled: e.isFeatureDisabled,
      );
    } catch (e) {
      log('[AiAssistantRepo] error: $e');
      return AiFailure(message: fallbackMsg);
    }
  }

  @override
  Future<AiResult<AiFeatureFlagsSnapshot>> fetchRemoteConfig({
    required String userId,
    required String platform,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'config',
          userId: userId,
          platform: platform,
        );
        return AiFeatureFlagsSnapshot.fromJson(
          Map<String, dynamic>.from(json),
        );
      });

  @override
  Future<AiResult<List<AiReplySuggestionItem>>> suggestReplies({
    required String coachId,
    required String traineeId,
    required AiReplyTone tone,
    required Map<String, Object?> traineeContext,
    required List<Map<String, String>> conversation,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'suggest-reply',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'traineeId': traineeId,
            'tone': tone.key,
            'trainee': traineeContext,
            'conversation': conversation,
          },
        );
        final raw = json['replies'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map(
              (e) =>
                  AiReplySuggestionItem.fromJson(Map<String, Object?>.from(e)),
            )
            .where((item) => item.text.isNotEmpty)
            .take(3)
            .toList();
      });

  @override
  Future<AiResult<AiChatEntry>> sendChat({
    required String userId,
    required String coachId,
    required String message,
    required String mode,
    Map<String, Object?> context = const {},
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'chat',
          userId: userId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'message': message,
            'mode': mode,
            'context': context,
          },
        );
        return AiChatEntry(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          isUser: false,
          text: json['answer']?.toString() ?? 'مش قادر أساعد دلوقتي، جرّب تاني',
          escalated: json['escalated'] == true,
          blockedSafety: json['blocked_safety'] == true,
          sourceFaqId: json['source_faq_id']?.toString(),
          createdAt: DateTime.now(),
        );
      });

  @override
  Future<AiResult<List<AiFaqItem>>> listFaqs({required String coachId}) =>
      _guard(() async {
        final json = await _client.invoke(
          'faqs/list',
          userId: coachId,
          platform: _platform,
          payload: {'coachId': coachId},
        );
        final raw = json['faqs'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map((e) => AiFaqItem.fromJson(Map<String, Object?>.from(e)))
            .toList();
      });

  @override
  Future<AiResult<AiFaqItem>> upsertFaq({
    String? id,
    required String coachId,
    required String question,
    required String answer,
    List<String> keywords = const [],
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'faqs/upsert',
          userId: coachId,
          platform: _platform,
          payload: {
            if (id != null && id.isNotEmpty) 'id': id,
            'coachId': coachId,
            'question': question,
            'answer': answer,
            'keywords': keywords,
          },
        );
        final raw = json['faq'];
        if (raw is! Map) {
          throw const AiGatewayException(
            status: 500,
            code: 'invalid_faq',
            message: 'تعذر حفظ السؤال، جرّب تاني',
          );
        }
        return AiFaqItem.fromJson(Map<String, Object?>.from(raw));
      });

  @override
  Future<AiResult<bool>> deleteFaq({
    required String id,
    required String coachId,
  }) =>
      _guard(() async {
        await _client.invoke(
          'faqs/delete',
          userId: coachId,
          platform: _platform,
          payload: {'id': id, 'coachId': coachId},
        );
        return true;
      });

  @override
  Future<AiResult<AiTraineeStatusData>> getTraineeStatus({
    required String userId,
    required String traineeId,
    required String traineeName,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'trainee-status',
          userId: userId,
          platform: _platform,
          payload: {'traineeId': traineeId, 'traineeName': traineeName},
        );
        return AiTraineeStatusData.fromJson(json);
      });

  @override
  Future<AiResult<List<AiPriorityAlertItem>>> getPriorityAlerts({
    required String userId,
    required List<Map<String, String>> trainees,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'priority-alerts',
          userId: userId,
          platform: _platform,
          payload: {'trainees': trainees},
        );
        final raw = json['alerts'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map((e) => AiPriorityAlertItem.fromJson(Map<String, Object?>.from(e)))
            .toList();
      });

  @override
  Future<AiResult<AiWeeklySummaryData>> getWeeklySummary({
    required String userId,
    required List<Map<String, String>> trainees,
    String? traineeId,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'weekly-summary',
          userId: userId,
          platform: _platform,
          payload: {
            'trainees': trainees,
            if (traineeId != null && traineeId.isNotEmpty)
              'traineeId': traineeId,
          },
        );
        return AiWeeklySummaryData.fromJson(json);
      });

  @override
  Future<AiResult<AiWeekComparisonData>> compareWeeks({
    required String userId,
    required String traineeId,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'compare-weeks',
          userId: userId,
          platform: _platform,
          payload: {'traineeId': traineeId},
        );
        return AiWeekComparisonData.fromJson(json);
      });

  @override
  Future<AiResult<AiWorkoutPlanDraft>> generateWorkoutPlan({
    required String userId,
    required String goal,
    required int daysPerWeek,
    required String level,
    required List<String> equipment,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/workout',
          userId: userId,
          platform: _platform,
          payload: {
            'goal': goal,
            'daysPerWeek': daysPerWeek,
            'level': level,
            'equipment': equipment,
          },
        );
        return AiWorkoutPlanDraft.fromJson(json);
      });

  @override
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
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'copilot/turn',
          userId: userId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'role': isCoach ? 'coach' : 'trainee',
            'displayName': displayName,
            'message': message,
            'history': history,
            if (focusTrainee != null) 'focusTrainee': focusTrainee.toJson(),
            if (isCoach && trainees.isNotEmpty)
              'trainees': trainees.map((t) => t.toJson()).toList(),
            if (isCoach) 'coachStats': coachStats,
            'faqMode': faqMode,
          },
        );
        return AiCopilotTurnResult.fromJson(json);
      });

  @override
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
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/nutrition',
          userId: userId,
          platform: _platform,
          payload: {
            'goal': goal,
            'weightKg': weightKg,
            if (heightCm != null && heightCm > 0) 'heightCm': heightCm,
            if (age != null && age > 0) 'age': age,
            if (gender != null && gender.isNotEmpty) 'gender': gender,
            if (trainingDays != null && trainingDays > 0)
              'trainingDays': trainingDays,
            if (mealsCount != null && mealsCount > 0) 'mealsCount': mealsCount,
            if (foodSystem != null && foodSystem.isNotEmpty)
              'foodSystem': foodSystem,
            'restrictions': restrictions,
          },
        );
        return AiNutritionPlanDraft.fromJson(json);
      });

  @override
  Future<AiResult<AiActivePlansContext>> getActivePlans({
    required String coachId,
    required String traineeId,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/active',
          userId: coachId,
          platform: _platform,
          payload: {'coachId': coachId, 'traineeId': traineeId},
        );
        return AiActivePlansContext.fromJson(json);
      });

  @override
  Future<AiResult<AiPlanDiffRevision>> commitWorkoutDraft({
    required String coachId,
    required String traineeId,
    required AiWorkoutPlanDraft draft,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/commit-workout',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'traineeId': traineeId,
            ...draft.toJson(),
          },
        );
        return AiPlanDiffRevision.fromJson(json);
      });

  @override
  Future<AiResult<AiPlanDiffRevision>> commitNutritionDraft({
    required String coachId,
    required String traineeId,
    required AiNutritionPlanDraft draft,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/commit-nutrition',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'traineeId': traineeId,
            ...draft.toJson(),
          },
        );
        return AiPlanDiffRevision.fromJson(json);
      });

  @override
  Future<AiResult<AiPlanDiffRevision>> previewPlanEdit({
    required String coachId,
    required String traineeId,
    required String planId,
    required String planType,
    required Map<String, Object?> currentPlan,
    required Map<String, Object?> proposedPlan,
    required String summaryAr,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/edit-preview',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'traineeId': traineeId,
            'planId': planId,
            'planType': planType,
            'currentPlan': currentPlan,
            'proposedPlan': proposedPlan,
            'summaryAr': summaryAr,
          },
        );
        return AiPlanDiffRevision.fromJson(json);
      });

  @override
  Future<AiResult<AiPlanDiffRevision>> applyPlanRevision({
    required String coachId,
    required AiPlanDiffRevision revision,
  }) =>
      _guard(() async {
        await _client.invoke(
          'plan/apply',
          userId: coachId,
          platform: _platform,
          payload: {'coachId': coachId, 'revisionId': revision.revisionId},
        );
        return revision.copyWith(status: 'applied');
      });

  @override
  Future<AiResult<AiPlanDiffRevision>> undoPlanRevision({
    required String coachId,
    required AiPlanDiffRevision revision,
  }) =>
      _guard(() async {
        await _client.invoke(
          'plan/undo',
          userId: coachId,
          platform: _platform,
          payload: {'coachId': coachId, 'revisionId': revision.revisionId},
        );
        return revision.copyWith(status: 'undone');
      });

  @override
  Future<AiResult<List<AiCatalogExercise>>> getExerciseAlternatives({
    required String userId,
    required String exerciseName,
    required String primaryMuscle,
    required List<String> availableEquipment,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'plan/exercise-alternatives',
          userId: userId,
          platform: _platform,
          payload: {
            'exerciseName': exerciseName,
            'primaryMuscle': primaryMuscle,
            'availableEquipment': availableEquipment,
          },
        );
        final raw = json['alternatives'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map(
              (e) => AiCatalogExercise.fromJson(Map<String, Object?>.from(e)),
            )
            .toList();
      });

  @override
  Future<AiResult<AiMetricResultData>> askMetrics({
    required String userId,
    required String question,
    required Map<String, Object?> coachStats,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'metrics',
          userId: userId,
          platform: _platform,
          payload: {'question': question, 'coachStats': coachStats},
        );
        return AiMetricResultData.fromJson(json);
      });

  @override
  Future<AiResult<List<AiTraineeLookupMatch>>> lookupTraineeByName({
    required String userId,
    required String query,
    required List<Map<String, String>> trainees,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'trainee-lookup',
          userId: userId,
          platform: _platform,
          payload: {'query': query, 'trainees': trainees},
        );
        final raw = json['matches'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map(
              (e) =>
                  AiTraineeLookupMatch.fromJson(Map<String, Object?>.from(e)),
            )
            .toList();
      });

  @override
  Future<AiResult<AiVoiceIntentResponse>> parseVoiceIntent({
    required String coachId,
    required String traineeId,
    required String planId,
    required String transcript,
    required Map<String, Object?> currentPlan,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'voice/intent',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'traineeId': traineeId,
            'planId': planId,
            'transcript': transcript,
            'currentPlan': currentPlan,
          },
        );
        return AiVoiceIntentResponse.fromJson(json);
      });

  @override
  Future<AiResult<bool>> scheduleReminder({
    required String coachId,
    required String traineeId,
    required AiReminderType type,
    required String title,
    required String body,
    required DateTime scheduledFor,
  }) =>
      _guard(() async {
        await _client.invoke(
          'reminders/schedule',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'traineeId': traineeId,
            'type': type.key,
            'title': title,
            'body': body,
            'scheduledFor': scheduledFor.toUtc().toIso8601String(),
          },
        );
        return true;
      });

  @override
  Future<void> submitFeedback({
    required String userId,
    required String featureFlag,
    required String rating,
    String? requestRef,
    String? reason,
  }) async {
    try {
      await _client.invoke(
        'feedback',
        userId: userId,
        platform: _platform,
        payload: {
          'featureFlag': featureFlag,
          'rating': rating,
          if (requestRef != null) 'requestRef': requestRef,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } catch (e) {
      log('[AiAssistantRepo] feedback skipped: $e');
    }
  }
}
