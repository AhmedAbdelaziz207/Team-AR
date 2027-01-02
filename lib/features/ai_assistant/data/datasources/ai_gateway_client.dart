import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';

/// Persists the last fetched remote AI feature flags snapshot for 24h TTL.
/// Always fails closed to [AiFeatureFlagsSnapshot.allOff] on error or expiry.
class AiFlagsLocalStore {
  static const String _cacheKey = 'team_ar_ai_flags_snapshot_v1';

  Future<AiFeatureFlagsSnapshot> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return AiFeatureFlagsSnapshot.allOff;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return AiFeatureFlagsSnapshot.allOff;
      final snapshot = AiFeatureFlagsSnapshot.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      if (snapshot.isCacheExpired) return AiFeatureFlagsSnapshot.allOff;
      return snapshot;
    } catch (e) {
      log('[AiFlagsLocalStore] failed reading cache, failing closed: $e');
      return AiFeatureFlagsSnapshot.allOff;
    }
  }

  Future<void> save(AiFeatureFlagsSnapshot snapshot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(snapshot.toJson()));
    } catch (e) {
      log('[AiFlagsLocalStore] failed saving cache: $e');
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheKey);
    } catch (_) {}
  }
}

/// HTTPS gateway client talking exclusively to the `ai-gateway` Edge Function.
/// Zero AI provider API keys ever exist in the client binary.
class AiGatewayClient {
  final SupabaseClient Function() _clientProvider;

  AiGatewayClient({SupabaseClient Function()? clientProvider})
      : _clientProvider = clientProvider ?? (() => Supabase.instance.client);

  Future<Map<String, String>> _headers(String platform) async {
    final token =
        (await SharedPreferencesHelper.getString(AppConstants.token))?.trim() ??
            '';
    return {
      'x-platform': platform,
      if (token.isNotEmpty) 'x-app-token': token,
    };
  }

  Future<Map<String, Object?>> invoke(
    String action, {
    required String userId,
    required String platform,
    Map<String, Object?> payload = const {},
  }) async {
    final headers = await _headers(platform);
    final resp = await _clientProvider()
        .functions
        .invoke(
          'ai-gateway',
          headers: headers,
          body: {
            'action': action,
            'userId': userId,
            'platform': platform,
            ...payload,
          },
        )
        .timeout(AiAssistantConfig.requestTimeout);

    if (resp.status >= 400) {
      final errMap = _decodeObject(resp.data);
      throw AiGatewayException(
        status: resp.status,
        code: errMap['error']?.toString() ?? 'http_${resp.status}',
        message: errMap['message']?.toString() ??
            'مش قادر أساعد دلوقتي، جرّب تاني',
      );
    }
    return _decodeObject(resp.data);
  }

  static Map<String, Object?> _decodeObject(Object? raw) {
    if (raw == null) return const {};
    if (raw is String) {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, Object?>.from(decoded) : const {};
    }
    if (raw is Map) return Map<String, Object?>.from(raw);
    return const {};
  }
}

class AiGatewayException implements Exception {
  final int status;
  final String code;
  final String message;

  const AiGatewayException({
    required this.status,
    required this.code,
    required this.message,
  });

  bool get isFeatureDisabled => status == 403 || code == 'feature_disabled';
}
