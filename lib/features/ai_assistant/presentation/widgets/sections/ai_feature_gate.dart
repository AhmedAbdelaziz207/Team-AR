import 'package:flutter/material.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';

/// Reactive fail-closed gate widget. Renders [SizedBox.shrink] (zero space,
/// zero side effects) whenever [flag] is OFF or the global kill switch is ON.
class AiFeatureGate extends StatelessWidget {
  final AiFeatureFlag flag;
  final WidgetBuilder builder;
  final Widget fallback;

  const AiFeatureGate({
    super.key,
    required this.flag,
    required this.builder,
    this.fallback = const SizedBox.shrink(),
  });

  @override
  Widget build(BuildContext context) {
    final service = AiFeatureFlagsService.instance;
    return ValueListenableBuilder<AiFeatureFlagsSnapshot>(
      valueListenable: service.notifier,
      builder: (context, snapshot, _) {
        final allowed = snapshot.isEnabled(
          flag,
          isIos: service.isIos,
          userId: service.currentUserId,
        );
        return allowed ? builder(context) : fallback;
      },
    );
  }
}

/// Renders [builder] if ANY AI feature flag (or trainee-facing flag) is active.
class AiAnyFeatureGate extends StatelessWidget {
  final bool traineeOnly;
  final WidgetBuilder builder;
  final Widget fallback;

  const AiAnyFeatureGate({
    super.key,
    this.traineeOnly = false,
    required this.builder,
    this.fallback = const SizedBox.shrink(),
  });

  @override
  Widget build(BuildContext context) {
    final service = AiFeatureFlagsService.instance;
    return ValueListenableBuilder<AiFeatureFlagsSnapshot>(
      valueListenable: service.notifier,
      builder: (context, snapshot, _) {
        final allowed = traineeOnly
            ? snapshot.isAnyTraineeEnabled(
                isIos: service.isIos,
                userId: service.currentUserId,
              )
            : snapshot.isAnyEnabled(
                isIos: service.isIos,
                userId: service.currentUserId,
              );
        return allowed ? builder(context) : fallback;
      },
    );
  }
}
