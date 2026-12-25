/// Centralized build-time & remote feature-flag configuration for the
/// Team-AR AI Assistant (Full Pre-Baked Dark Launch).
///
/// Hard rules:
/// 1. ALL 17 AI features ship compiled in the binary, completely HIDDEN (OFF).
/// 2. Fail-closed: offline, unconfigured, expired cache, or server error = ALL OFF.
/// 3. Remote flags support platform toggles, per-user allowlist (for safe coach
///    or store-reviewer preview), deterministic rollout %, and global kill switch.
class AiAssistantConfig {
  AiAssistantConfig._();

  static const String gatewayBaseUrl = String.fromEnvironment(
    'AI_GATEWAY_URL',
    defaultValue:
        'https://exiovcdrkakpwpvuplzb.supabase.co/functions/v1/ai-gateway',
  );

  static const String sentryDsn = String.fromEnvironment(
    'SENTRY_DSN',
    defaultValue: '',
  );

  static const String deepLinkScheme = 'teamar';

  static const Duration configCacheTtl = Duration(hours: 24);
  static const Duration requestTimeout = Duration(seconds: 22);
}

/// All 17 remote feature flag keys matching the AI Assistant architecture spec.
enum AiFeatureFlag {
  suggestReply('ai_suggest_reply'),
  toneAdaptation('ai_tone_adaptation'),
  workoutReminder('ai_workout_reminder'),
  mealAppointmentReminder('ai_meal_appointment_reminder'),
  faqAutoReply('ai_faq_auto_reply'),
  inactivityNudge('ai_inactivity_nudge'),
  traineeStatusCard('ai_trainee_status'),
  priorityAlerts('ai_priority_alerts'),
  weeklySummary('ai_weekly_summary'),
  compareWeeks('ai_compare_weeks'),
  workoutPlanGenerator('ai_plan_workout'),
  nutritionPlanGenerator('ai_plan_nutrition'),
  planVoiceTextEdit('ai_plan_edit'),
  exerciseAlternatives('ai_exercise_alternatives'),
  metricsQa('ai_metrics'),
  traineeLookupByName('ai_trainee_lookup'),
  voiceCommands('ai_voice_commands');

  final String key;
  const AiFeatureFlag(this.key);

  static const List<AiFeatureFlag> traineeFacing = [
    AiFeatureFlag.faqAutoReply,
    AiFeatureFlag.workoutReminder,
    AiFeatureFlag.mealAppointmentReminder,
    AiFeatureFlag.inactivityNudge,
    AiFeatureFlag.weeklySummary,
    AiFeatureFlag.compareWeeks,
    AiFeatureFlag.exerciseAlternatives,
  ];
}

/// Immutable snapshot of remote flags. Defaults to completely OFF (fail-closed).
class AiFeatureFlagsSnapshot {
  final bool killSwitch;
  final bool enabledAndroid;
  final bool enabledIos;
  final int rolloutPercent;
  final Set<String> allowedUserIds;
  final String promptVersion;
  final int inactivityHours;
  final int highRiskDays;
  final int mediumRiskDays;
  final Map<String, bool> flags;
  final DateTime? fetchedAt;

  const AiFeatureFlagsSnapshot({
    this.killSwitch = true,
    this.enabledAndroid = false,
    this.enabledIos = false,
    this.rolloutPercent = 0,
    this.allowedUserIds = const {},
    this.promptVersion = 'v0',
    this.inactivityHours = 48,
    this.highRiskDays = 7,
    this.mediumRiskDays = 4,
    this.flags = const {},
    this.fetchedAt,
  });

  static const AiFeatureFlagsSnapshot allOff = AiFeatureFlagsSnapshot();

  bool get isCacheExpired {
    final ts = fetchedAt;
    if (ts == null) return true;
    return DateTime.now().toUtc().difference(ts) >=
        AiAssistantConfig.configCacheTtl;
  }

  /// Evaluates whether [flag] is active for the current platform and [userId].
  /// Always fail-closed when [killSwitch] is true or platform is disabled.
  bool isEnabled(
    AiFeatureFlag flag, {
    required bool isIos,
    String? userId,
  }) {
    if (killSwitch) return false;
    if (isIos && !enabledIos) return false;
    if (!isIos && !enabledAndroid) return false;
    if (flags[flag.key] != true) return false;
    return _isUserEligible(userId);
  }

  bool isAnyEnabled({required bool isIos, String? userId}) {
    for (final flag in AiFeatureFlag.values) {
      if (isEnabled(flag, isIos: isIos, userId: userId)) return true;
    }
    return false;
  }

  bool isAnyTraineeEnabled({required bool isIos, String? userId}) {
    for (final flag in AiFeatureFlag.traineeFacing) {
      if (isEnabled(flag, isIos: isIos, userId: userId)) return true;
    }
    return false;
  }

  bool _isUserEligible(String? userId) {
    final cleanId = (userId ?? '').trim();
    if (allowedUserIds.isNotEmpty && allowedUserIds.contains(cleanId)) {
      return true;
    }
    if (rolloutPercent >= 100) return true;
    if (rolloutPercent <= 0) return false;
    if (cleanId.isEmpty) return false;
    return deterministicBucket(cleanId) < rolloutPercent;
  }

  /// Deterministic FNV-1a 32-bit hash mapped to `[0, 99]` so a user's rollout
  /// eligibility never flickers across sessions.
  static int deterministicBucket(String value) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < value.length; i++) {
      hash ^= value.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash % 100;
  }

  factory AiFeatureFlagsSnapshot.fromJson(
    Map<String, dynamic> json, {
    DateTime? fetchedAtOverride,
  }) {
    final rawFlags = json['flags'];
    final parsedFlags = <String, bool>{};
    if (rawFlags is Map) {
      for (final entry in rawFlags.entries) {
        parsedFlags[entry.key.toString()] = entry.value == true;
      }
    }

    final rawAllowed = json['allowed_user_ids'];
    final parsedAllowed = <String>{};
    if (rawAllowed is List) {
      for (final item in rawAllowed) {
        final id = item?.toString().trim() ?? '';
        if (id.isNotEmpty) parsedAllowed.add(id);
      }
    }

    final rawFetched = json['fetched_at']?.toString();
    final parsedFetched = fetchedAtOverride ??
        (rawFetched != null ? DateTime.tryParse(rawFetched)?.toUtc() : null) ??
        DateTime.now().toUtc();

    return AiFeatureFlagsSnapshot(
      killSwitch: json['kill_switch'] != false,
      enabledAndroid: json['ai_enabled_android'] == true,
      enabledIos: json['ai_enabled_ios'] == true,
      rolloutPercent:
          ((json['rollout_percent'] as num?)?.toInt() ?? 0).clamp(0, 100),
      allowedUserIds: parsedAllowed,
      promptVersion: json['prompt_version']?.toString().trim().isNotEmpty == true
          ? json['prompt_version'].toString().trim()
          : 'v0',
      inactivityHours:
          ((json['inactivity_hours'] as num?)?.toInt() ?? 48).clamp(12, 336),
      highRiskDays:
          ((json['high_risk_days'] as num?)?.toInt() ?? 7).clamp(2, 60),
      mediumRiskDays:
          ((json['medium_risk_days'] as num?)?.toInt() ?? 4).clamp(1, 30),
      flags: parsedFlags,
      fetchedAt: parsedFetched,
    );
  }

  Map<String, dynamic> toJson() => {
        'kill_switch': killSwitch,
        'ai_enabled_android': enabledAndroid,
        'ai_enabled_ios': enabledIos,
        'rollout_percent': rolloutPercent,
        'allowed_user_ids': allowedUserIds.toList(),
        'prompt_version': promptVersion,
        'inactivity_hours': inactivityHours,
        'high_risk_days': highRiskDays,
        'medium_risk_days': mediumRiskDays,
        'flags': flags,
        'fetched_at': fetchedAt?.toUtc().toIso8601String(),
      };
}
