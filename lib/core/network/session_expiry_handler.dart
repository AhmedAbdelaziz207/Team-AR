import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/navigation_service.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';

/// Coordinates idempotent session cleanup and login redirection on HTTP 401.
class SessionExpiryHandler {
  SessionExpiryHandler._();

  static bool _isHandlingExpiry = false;

  /// Optional test hook to override session clearing/navigation in unit tests.
  @visibleForTesting
  static Future<void> Function()? onUnauthorizedOverride;

  /// Clears stored auth credentials and navigates to [Routes.login] once,
  /// suppressing duplicate redirects caused by parallel failing requests.
  static Future<void> handleUnauthorized({
    VoidCallback? clearInMemoryToken,
  }) async {
    if (_isHandlingExpiry) return;
    _isHandlingExpiry = true;

    try {
      clearInMemoryToken?.call();

      if (onUnauthorizedOverride != null) {
        await onUnauthorizedOverride!();
        return;
      }

      await AiFeatureFlagsService.instance.resetOnLogout();
      await SharedPreferencesHelper.removeAll();
      log('SessionExpiryHandler: cleared expired session, redirecting to login.');

      void navigate() {
        final navState = NavigationService.navigatorKey.currentState;
        if (navState == null) return;

        navState.pushNamedAndRemoveUntil(Routes.login, (route) => false);

        final ctx = NavigationService.context;
        if (ctx != null && ctx.mounted) {
          ScaffoldMessenger.of(ctx).showSnackBar(
            SnackBar(
              content: Text(
                safeTr(
                  'errors.sessionExpired',
                  fallback: 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مرة أخرى',
                  context: ctx,
                ),
              ),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }

      if (NavigationService.navigatorKey.currentState != null) {
        navigate();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => navigate());
      }
    } catch (e) {
      log('SessionExpiryHandler error: $e');
    } finally {
      // Allow future session-expiry handling after navigation settles.
      Future.delayed(const Duration(seconds: 2), () {
        _isHandlingExpiry = false;
      });
    }
  }
}
