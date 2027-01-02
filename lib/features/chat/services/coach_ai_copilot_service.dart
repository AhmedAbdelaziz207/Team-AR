import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/features/chat/model/chat_model.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';

class CoachReplySuggestion {
  final String tone;
  final String text;

  const CoachReplySuggestion({required this.tone, required this.text});

  factory CoachReplySuggestion.fromJson(Map<String, dynamic> json) =>
      CoachReplySuggestion(
        tone: json['tone']?.toString().trim() ?? 'رد',
        text: json['text']?.toString().trim() ?? '',
      );
}

/// Phase 1 Coach AI Copilot client:
/// - Human-voice auto-welcome for new trainees (idempotent, never mentions AI/bot).
/// - Silent coach writing-style learning from outgoing messages (12h throttle).
/// - Coach-only smart reply suggestions grounded in the trainee's profile & chat.
class CoachAiCopilotService {
  static const String _welcomePrefix = 'coach_ai_welcome_sent_';
  static const String _styleSyncPrefix = 'coach_ai_style_sync_';
  static const Duration _styleThrottle = Duration(hours: 12);

  final SupabaseClient Function() _clientProvider;

  CoachAiCopilotService({SupabaseClient Function()? clientProvider})
      : _clientProvider = clientProvider ?? (() => Supabase.instance.client);

  static bool isCoachOrAdminRole(String? role) => const {
        'admin',
        'adimn',
        'administrator',
        'trainer',
      }.contains((role ?? '').trim().toLowerCase());

  static String buildFallbackWelcome({String? name, String? goal}) {
    final firstName = (name ?? '').trim().split(RegExp(r'\s+')).firstWhere(
          (p) => p.isNotEmpty,
          orElse: () => 'يا بطل',
        );
    final cleanGoal = (goal ?? '').trim();
    if (cleanGoal.isNotEmpty) {
      return 'منور يا $firstName 💪 مبسوط إننا هنبدأ رحلة «$cleanGoal» مع بعض. '
          'طمّني عليك، بتحب تتمرن الصبح ولا بالليل عشان نظبط الجدول على يومك؟';
    }
    return 'منور يا $firstName 💪 أهلاً بيك معايا. '
        'طمّني إيه هدفك الفترة دي ومواعيدك المناسبة للتمرين عشان نبدأ صح؟';
  }

  static Map<String, dynamic> traineeProfilePayload({
    String? name,
    String? goal,
    num? weightKg,
    int? heightCm,
    int? age,
    int? trainingDays,
    String? foodSystem,
    String? painOrInjury,
    String? allergy,
    int? remindDays,
  }) =>
      {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (goal != null && goal.trim().isNotEmpty) 'goal': goal.trim(),
        if (weightKg != null && weightKg > 0) 'weight_kg': weightKg,
        if (heightCm != null && heightCm > 0) 'height_cm': heightCm,
        if (age != null && age > 0) 'age': age,
        if (trainingDays != null && trainingDays > 0)
          'training_days': trainingDays,
        if (foodSystem != null && foodSystem.trim().isNotEmpty)
          'food_system': foodSystem.trim(),
        if (painOrInjury != null && painOrInjury.trim().isNotEmpty)
          'pain_or_injury': painOrInjury.trim(),
        if (allergy != null && allergy.trim().isNotEmpty)
          'allergy': allergy.trim(),
        if (remindDays != null) 'remind_days': remindDays,
      };

  Future<Map<String, String>> _authHeaders() async {
    final token =
        (await SharedPreferencesHelper.getString(AppConstants.token))?.trim() ??
            '';
    return token.isNotEmpty ? {'x-app-token': token} : const {};
  }

  /// Returns a personalized welcome message in the coach's authentic voice,
  /// or `null` if a welcome was already sent to [traineeId].
  Future<String?> generateWelcomeMessage({
    required String coachId,
    required String traineeId,
    required Map<String, dynamic> traineeProfile,
  }) async {
    final cleanTraineeId = traineeId.trim();
    if (cleanTraineeId.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('$_welcomePrefix$cleanTraineeId') == true) {
        return null;
      }
    }

    String? message;
    try {
      final headers = await _authHeaders();
      final resp = await _clientProvider()
          .functions
          .invoke(
            'coach-ai-copilot',
            headers: headers,
            body: {
              'action': 'welcome',
              'coachId': coachId.trim(),
              'traineeId': cleanTraineeId,
              'trainee': traineeProfile,
            },
          )
          .timeout(const Duration(seconds: 15));

      final map = _decodeMap(resp.data);
      if (map['already_sent'] == true) {
        await _markLocalWelcome(cleanTraineeId);
        return null;
      }
      final candidate = map['message']?.toString().trim() ?? '';
      if (candidate.length >= 12) message = candidate;
    } catch (e) {
      log('CoachAiCopilotService.generateWelcomeMessage fallback: $e');
    }

    message ??= buildFallbackWelcome(
      name: traineeProfile['name']?.toString(),
      goal: traineeProfile['goal']?.toString(),
    );

    await _markLocalWelcome(cleanTraineeId);
    return message;
  }

  /// Silently analyzes the coach's recent real messages every 12h.
  Future<void> learnCoachStyleSilently(String coachId) async {
    final cleanCoachId = coachId.trim();
    if (cleanCoachId.isEmpty || cleanCoachId == 'admin') return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastRaw = prefs.getInt('$_styleSyncPrefix$cleanCoachId');
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (lastRaw != null &&
          nowMs - lastRaw < _styleThrottle.inMilliseconds) {
        return;
      }
      await prefs.setInt('$_styleSyncPrefix$cleanCoachId', nowMs);

      final headers = await _authHeaders();
      await _clientProvider()
          .functions
          .invoke(
            'coach-ai-copilot',
            headers: headers,
            body: {'action': 'learn_style', 'coachId': cleanCoachId},
          )
          .timeout(const Duration(seconds: 18));
    } catch (e) {
      log('CoachAiCopilotService.learnCoachStyleSilently skipped: $e');
    }
  }

  /// Fetches 3 coach-voiced reply suggestions grounded in the trainee's profile
  /// and latest messages. Safe to call exclusively from Coach/Admin accounts.
  Future<List<CoachReplySuggestion>> fetchReplySuggestions({
    required String coachId,
    required String traineeId,
    required String traineeName,
    required List<ChatMessageModel> recentMessages,
  }) async {
    if (coachId.trim().isEmpty || traineeId.trim().isEmpty) return const [];

    TraineeModel? profile;
    try {
      final api = getIt<ApiService>();
      final repo = TraineesRepository(api);
      profile = await repo.getCachedLoggedUser(traineeId);
      if (profile == null) {
        final remote = await repo.getLoggedUser(traineeId);
        profile = remote.whenOrNull(success: (t) => t);
      }
    } catch (_) {}

    final traineePayload = traineeProfilePayload(
      name: profile?.userName ?? traineeName,
      goal: profile?.aimOfJoin,
      weightKg: profile?.weight,
      heightCm: profile?.long,
      age: profile?.age,
      trainingDays: profile?.numberOfDays,
      foodSystem: profile?.foodSystem,
      painOrInjury: profile?.anyPains,
      allergy: profile?.allergyOfFood,
      remindDays: profile?.remindDays,
    );

    final tail = recentMessages.length > 10
        ? recentMessages.sublist(recentMessages.length - 10)
        : recentMessages;
    final convo = tail
        .where((m) => (m.message ?? '').trim().isNotEmpty)
        .map(
          (m) => {
            'role': m.senderId == coachId ? 'coach' : 'trainee',
            'text': m.message!.trim(),
          },
        )
        .toList();

    try {
      final headers = await _authHeaders();
      final resp = await _clientProvider()
          .functions
          .invoke(
            'coach-ai-copilot',
            headers: headers,
            body: {
              'action': 'reply_suggestions',
              'coachId': coachId.trim(),
              'traineeId': traineeId.trim(),
              'trainee': traineePayload,
              'conversation': convo,
            },
          )
          .timeout(const Duration(seconds: 22));

      final map = _decodeMap(resp.data);
      final raw = map['replies'] as List? ?? const [];
      return raw
          .whereType<Map>()
          .map((e) => CoachReplySuggestion.fromJson(Map<String, dynamic>.from(e)))
          .where((s) => s.text.isNotEmpty)
          .take(3)
          .toList();
    } catch (e) {
      log('CoachAiCopilotService.fetchReplySuggestions error: $e');
      return const [];
    }
  }

  Future<void> recordReplySelection({
    required String coachId,
    required String traineeId,
    required String suggestedText,
    required String finalSentText,
  }) async {
    if (coachId.isEmpty || traineeId.isEmpty || suggestedText.isEmpty) return;
    try {
      final headers = await _authHeaders();
      await _clientProvider().functions.invoke(
        'coach-ai-copilot',
        headers: headers,
        body: {
          'action': 'record_reply_feedback',
          'coachId': coachId,
          'traineeId': traineeId,
          'suggestedText': suggestedText,
          'finalSentText': finalSentText,
        },
      );
    } catch (_) {}
  }

  Future<void> _markLocalWelcome(String traineeId) async {
    if (traineeId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_welcomePrefix$traineeId', true);
    } catch (_) {}
  }

  static Map<String, dynamic> _decodeMap(Object? raw) {
    if (raw == null) return const {};
    if (raw is String) {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
    }
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const {};
  }
}
