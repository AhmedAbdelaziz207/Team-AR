import 'dart:async';
import 'dart:developer';

import 'package:app_links/app_links.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/routing/navigation_service.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';

/// Handles `teamar://` deep links for AI reminders and future routes.
/// Strictly NO-OP while AI feature flags are OFF (zero navigation surprises).
class AiDeepLinkService {
  AiDeepLinkService._();
  static final AiDeepLinkService instance = AiDeepLinkService._();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  void startListening() {
    _sub?.cancel();
    try {
      _sub = _appLinks.uriLinkStream.listen(
        _handleUri,
        onError: (Object err) => log('[AiDeepLinkService] error: $err'),
      );
    } catch (e) {
      log('[AiDeepLinkService] unavailable: $e');
    }
  }

  void _handleUri(Uri uri) {
    if (uri.scheme != AiAssistantConfig.deepLinkScheme) return;
    if (!AiFeatureFlagsService.instance.isAnyEnabled()) return;

    final nav = NavigationService.navigatorKey.currentState;
    if (nav == null) return;

    if (uri.host == 'ai' || uri.host == 'trainee' || uri.host == 'plan') {
      final targetId =
          uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
      nav.pushNamed(
        Routes.aiAssistantHub,
        arguments: {
          'section': uri.host,
          if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
        },
      );
    }
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
