import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/network/api_endpoints.dart';
import 'package:team_ar/core/network/dio_factory.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';

typedef RefreshResult = ({
  String? token,
  bool invalidCredentials,
  bool networkError,
});

/// Securely persists user login credentials encrypted with AES-256-CBC and
/// performs single-flight silent session renewal when a JWT expires or returns 401.
class SessionAutoRefreshService {
  SessionAutoRefreshService._();

  static const String _vaultKeyPref = 'session_vault_master_key_v1';
  static const String _credsPref = 'session_vault_credentials_v1';

  static Completer<RefreshResult>? _inFlightRefresh;

  /// Optional test hook to override silent refresh behavior in unit tests.
  @visibleForTesting
  static Future<RefreshResult> Function()? refreshOverride;

  /// Encrypts and stores [email] and [password] locally for silent renewal.
  static Future<void> saveCredentials({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) return;

    try {
      final key = await _getOrCreateMasterKey();
      final iv = enc.IV.fromSecureRandom(16);
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

      final payload = jsonEncode({
        'email': trimmedEmail,
        'password': password,
      });
      final encrypted = encrypter.encrypt(payload, iv: iv);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_credsPref, '${iv.base64}:${encrypted.base64}');
    } catch (e) {
      log('SessionAutoRefreshService.saveCredentials error: $e');
    }
  }

  /// Decrypts and returns stored credentials, or `null` if unavailable/corrupt.
  static Future<({String email, String password})?> readCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_credsPref);
      final keyB64 = prefs.getString(_vaultKeyPref);
      if (raw == null || raw.isEmpty || keyB64 == null || keyB64.isEmpty) {
        return null;
      }

      final sepIndex = raw.indexOf(':');
      if (sepIndex <= 0 || sepIndex >= raw.length - 1) return null;

      final iv = enc.IV.fromBase64(raw.substring(0, sepIndex));
      final encrypted = enc.Encrypted.fromBase64(raw.substring(sepIndex + 1));
      final key = enc.Key.fromBase64(keyB64);

      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      final decrypted = encrypter.decrypt(encrypted, iv: iv);
      final decoded = jsonDecode(decrypted);
      if (decoded is! Map) return null;

      final email = decoded['email']?.toString().trim() ?? '';
      final password = decoded['password']?.toString() ?? '';
      if (email.isEmpty || password.isEmpty) return null;

      return (email: email, password: password);
    } catch (e) {
      log('SessionAutoRefreshService.readCredentials error: $e');
      return null;
    }
  }

  /// Clears stored encrypted credentials (e.g. on explicit logout/delete account).
  static Future<void> clearCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_credsPref);
    } catch (e) {
      log('SessionAutoRefreshService.clearCredentials error: $e');
    }
  }

  /// Silently renews the backend JWT token using stored encrypted credentials.
  ///
  /// Concurrent calls coalesce into a single network request.
  static Future<RefreshResult> refreshSession({Dio? clientOverride}) async {
    if (refreshOverride != null) {
      return refreshOverride!();
    }

    if (_inFlightRefresh != null && !_inFlightRefresh!.isCompleted) {
      return _inFlightRefresh!.future;
    }

    final completer = Completer<RefreshResult>();
    _inFlightRefresh = completer;

    try {
      final result = await _performRefresh(clientOverride: clientOverride);
      if (!completer.isCompleted) {
        completer.complete(result);
      }
      return result;
    } catch (e) {
      const fallback = (
        token: null,
        invalidCredentials: false,
        networkError: true,
      );
      if (!completer.isCompleted) {
        completer.complete(fallback);
      }
      return fallback;
    } finally {
      _inFlightRefresh = null;
    }
  }

  static Future<RefreshResult> _performRefresh({Dio? clientOverride}) async {
    final creds = await readCredentials();
    if (creds == null) {
      return (token: null, invalidCredentials: true, networkError: false);
    }

    final dio = clientOverride ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        );

    try {
      final response = await dio.post<dynamic>(
        '${ApiEndPoints.baseUrl}${ApiEndPoints.login}',
        data: {
          'email': creds.email,
          'password': creds.password,
        },
      );

      final data = _decodeResponseMap(response.data);
      final token = data?['token']?.toString().trim();

      if (token != null && token.isNotEmpty) {
        await SharedPreferencesHelper.setString(AppConstants.token, token);
        DioFactory.setTokenIntoHeaderAfterLogin(token);

        final returnedId =
            data?['id']?.toString().trim() ?? JwtHelper.extractUserId(token);
        if (returnedId != null && returnedId.isNotEmpty) {
          await SharedPreferencesHelper.setString(
            AppConstants.userId,
            returnedId,
          );
        }

        log('SessionAutoRefreshService: token silently refreshed.');
        return (token: token, invalidCredentials: false, networkError: false);
      }

      return (token: null, invalidCredentials: false, networkError: true);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        log('SessionAutoRefreshService: stored credentials rejected ($status).');
        return (token: null, invalidCredentials: true, networkError: false);
      }
      log('SessionAutoRefreshService: network/server error during refresh: ${e.type} ($status)');
      return (token: null, invalidCredentials: false, networkError: true);
    } catch (e) {
      log('SessionAutoRefreshService: unexpected refresh error: $e');
      return (token: null, invalidCredentials: false, networkError: true);
    }
  }

  static Map<String, dynamic>? _decodeResponseMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  static Future<enc.Key> _getOrCreateMasterKey() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_vaultKeyPref);
    if (existing != null && existing.isNotEmpty) {
      try {
        return enc.Key.fromBase64(existing);
      } catch (_) {}
    }

    final random = math.Random.secure();
    final bytes = Uint8List.fromList(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    final key = enc.Key(bytes);
    await prefs.setString(_vaultKeyPref, key.base64);
    return key;
  }
}
