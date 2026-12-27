import 'dart:developer';

import 'package:team_ar/features/ai_assistant/data/datasources/ai_gateway_client.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_fusion_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';

/// Isolated data service for Team-AR x KORVIA AI 2.5 Fusion features:
/// - Active-Workout Exercise Explainer
/// - Structured Coach-First Change Requests
/// - Hybrid Coach DNA Vault + Auto-Rule Approval
/// - 60-Second Friday Weekly Triage Deck
class AiFusionService {
  final AiGatewayClient _client;
  final String _platform;

  const AiFusionService(this._client, {required String platform})
      : _platform = platform;

  Future<AiResult<T>> _guard<T>(Future<T> Function() fn) async {
    try {
      return AiSuccess(await fn());
    } on AiGatewayException catch (e) {
      return AiFailure(
        message: e.message,
        code: e.code,
        isDisabled: e.isFeatureDisabled,
      );
    } catch (e) {
      log('[AiFusionService] error: $e');
      return const AiFailure(message: 'مش قادر أساعد دلوقتي، جرّب تاني');
    }
  }

  Future<AiResult<AiExerciseExplanationData>> explainExercise({
    required String userId,
    required String exerciseName,
    required int targetSets,
    required String targetReps,
    required String tempo,
    required int rir,
    String coachTip = '',
    String? question,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'trainee/explain-exercise',
          userId: userId,
          platform: _platform,
          payload: {
            'exerciseName': exerciseName,
            'targetSets': targetSets,
            'targetReps': targetReps,
            'tempo': tempo,
            'rir': rir,
            'coachTip': coachTip,
            if (question != null && question.trim().isNotEmpty)
              'question': question.trim(),
          },
        );
        return AiExerciseExplanationData.fromJson(json);
      });

  Future<AiResult<bool>> submitChangeRequest({
    required String traineeId,
    required String traineeName,
    required String coachId,
    required String requestType,
    required String title,
    required String details,
  }) =>
      _guard(() async {
        await _client.invoke(
          'change-requests/submit',
          userId: traineeId,
          platform: _platform,
          payload: {
            'traineeId': traineeId,
            'traineeName': traineeName,
            'coachId': coachId,
            'requestType': requestType,
            'title': title,
            'details': details,
          },
        );
        return true;
      });

  Future<AiResult<bool>> resolveChangeRequest({
    required String coachId,
    required String requestId,
    required bool approved,
    String? coachReply,
  }) =>
      _guard(() async {
        await _client.invoke(
          'change-requests/resolve',
          userId: coachId,
          platform: _platform,
          payload: {
            'requestId': requestId,
            'status': approved ? 'approved' : 'declined',
            if (coachReply != null && coachReply.trim().isNotEmpty)
              'coachReply': coachReply.trim(),
          },
        );
        return true;
      });

  Future<AiResult<List<AiCoachDnaRuleItem>>> listCoachDnaRules({
    required String coachId,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'coach-dna/list',
          userId: coachId,
          platform: _platform,
          payload: {'coachId': coachId},
        );
        final raw = json['rules'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map(
              (r) => AiCoachDnaRuleItem.fromJson(Map<String, Object?>.from(r)),
            )
            .toList();
      });

  Future<AiResult<AiCoachDnaRuleItem>> addCoachDnaRule({
    required String coachId,
    required String category,
    required String ruleText,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'coach-dna/upsert',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'category': category,
            'ruleText': ruleText,
          },
        );
        final raw = json['rule'];
        if (raw is! Map) {
          throw const AiGatewayException(
            status: 400,
            code: 'invalid_rule',
            message: 'يرجى كتابة قاعدة واضحة',
          );
        }
        return AiCoachDnaRuleItem.fromJson(Map<String, Object?>.from(raw));
      });

  Future<AiResult<bool>> decideProposedRule({
    required String coachId,
    required String ruleId,
    required bool approve,
  }) =>
      _guard(() async {
        await _client.invoke(
          'coach-dna/decide',
          userId: coachId,
          platform: _platform,
          payload: {
            'coachId': coachId,
            'ruleId': ruleId,
            'approve': approve,
          },
        );
        return true;
      });

  Future<AiResult<List<AiFridayTriageCardData>>> loadFridayTriageDeck({
    required String coachId,
    required List<Map<String, String>> trainees,
  }) =>
      _guard(() async {
        final json = await _client.invoke(
          'coach/friday-triage',
          userId: coachId,
          platform: _platform,
          payload: {'coachId': coachId, 'trainees': trainees},
        );
        final raw = json['cards'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map(
              (c) =>
                  AiFridayTriageCardData.fromJson(Map<String, Object?>.from(c)),
            )
            .toList();
      });
}
