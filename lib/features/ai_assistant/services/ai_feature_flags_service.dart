import 'dart:async';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/features/ai_assistant/data/datasources/ai_gateway_client.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

/// Singleton reactive feature-flag evaluator for the Team-AR AI Assistant.
///
/// Guarantees:
/// - Fail-closed default (`allOff` = kill_switch: true).
/// - Zero startup network blocking (reads local cache first).
/// - Supports per-user allowlist, deterministic rollout %, and platform switches.
/// - Zero UI / zero permission requests / zero AI calls when flags are OFF.
class AiFeatureFlagsService {
  AiFeatureFlagsService._();
  static final AiFeatureFlagsService instance = AiFeatureFlagsService._();

  final ValueNotifier<AiFeatureFlagsSnapshot> notifier =
      ValueNotifier<AiFeatureFlagsSnapshot>(AiFeatureFlagsSnapshot.allOff);

  final AiFlagsLocalStore _store = AiFlagsLocalStore();
  AiAssistantRepository? _repository;
  String? _currentUserId;
  bool _isRefreshing = false;

  bool get isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  String get platformName => isIos ? 'ios' : 'android';

  AiFeatureFlagsSnapshot get snapshot => notifier.value;

  String? get currentUserId => _currentUserId;

  void attachRepository(AiAssistantRepository repository) {
    _repository = repository;
  }

  void setCurrentUserId(String? userId) {
    _currentUserId = userId?.trim();
  }

  /// Loads cached flags safely (never touches the network synchronously).
  Future<void> initializeFromCache({String? userId}) async {
    if (userId != null) _currentUserId = userId.trim();
    final cached = await _store.load();
    notifier.value = cached;
  }

  /// Silently fetches remote config only when cache TTL expired (24h) or [force].
  Future<void> refreshIfNeeded({bool force = false, String? userId}) async {
    if (userId != null && userId.trim().isNotEmpty) {
      _currentUserId = userId.trim();
    }
    final repo = _repository;
    if (repo == null || _isRefreshing) return;
    if (!force && !notifier.value.isCacheExpired) return;

    _isRefreshing = true;
    try {
      final result = await repo.fetchRemoteConfig(
        userId: _currentUserId ?? '',
        platform: platformName,
      );
      if (result is AiSuccess<AiFeatureFlagsSnapshot>) {
        notifier.value = result.data;
        await _store.save(result.data);
      }
      // On error, keep existing fail-closed state without throwing.
    } catch (e) {
      log('[AiFeatureFlagsService] refresh skipped: $e');
    } finally {
      _isRefreshing = false;
    }
  }

  bool isEnabled(AiFeatureFlag flag, {String? userId}) =>
      notifier.value.isEnabled(
        flag,
        isIos: isIos,
        userId: userId ?? _currentUserId,
      );

  bool isAnyEnabled({String? userId}) => notifier.value.isAnyEnabled(
        isIos: isIos,
        userId: userId ?? _currentUserId,
      );

  bool isAnyTraineeEnabled({String? userId}) =>
      notifier.value.isAnyTraineeEnabled(
        isIos: isIos,
        userId: userId ?? _currentUserId,
      );

  Future<void> resetOnLogout() async {
    _currentUserId = null;
    notifier.value = AiFeatureFlagsSnapshot.allOff;
    await _store.clear();
  }

  @visibleForTesting
  void setSnapshotForTest(AiFeatureFlagsSnapshot snap, {String? userId}) {
    _currentUserId = userId;
    notifier.value = snap;
  }
}
