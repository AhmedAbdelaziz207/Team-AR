import 'dart:convert';

/// Pure-Dart utility for inspecting JWT payloads without extra dependencies.
class JwtHelper {
  JwtHelper._();

  /// Decodes the JSON payload of a JWT token, returning `null` if invalid.
  static Map<String, dynamic>? decodePayload(String? token) {
    if (token == null || token.trim().isEmpty) return null;
    final parts = token.trim().split('.');
    if (parts.length != 3) return null;

    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is Map<String, dynamic>) {
        return payload;
      }
      if (payload is Map) {
        return Map<String, dynamic>.from(payload);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Returns `true` when [token] carries an `exp` claim that has passed
  /// (accounting for [clockSkew]).
  ///
  /// Non-JWT tokens or tokens without an `exp` claim return `false` so the
  /// backend remains the final authority.
  static bool isTokenExpired(
    String? token, {
    Duration clockSkew = const Duration(seconds: 30),
  }) {
    final payload = decodePayload(token);
    if (payload == null) return false;

    final rawExp = payload['exp'];
    final expSeconds =
        rawExp is num ? rawExp.toInt() : int.tryParse(rawExp?.toString() ?? '');
    if (expSeconds == null) return false;

    final expiresAt = DateTime.fromMillisecondsSinceEpoch(
      expSeconds * 1000,
      isUtc: true,
    );
    final nowWithSkew = DateTime.now().toUtc().add(clockSkew);
    return !expiresAt.isAfter(nowWithSkew);
  }

  /// Extracts a user identifier claim from [token], if present.
  static String? extractUserId(String? token) {
    final payload = decodePayload(token);
    if (payload == null) return null;

    final rawId = payload['nameid'] ??
        payload['sub'] ??
        payload[
            'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier'] ??
        payload['UserId'] ??
        payload['id'];
    final value = rawId?.toString().trim();
    return (value == null || value.isEmpty) ? null : value;
  }
}
