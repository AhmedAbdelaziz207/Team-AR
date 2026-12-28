import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

/// SharedPreferences local cache and merge helper for food scan history.
class FoodScanLocalStore {
  static const String historyPrefPrefix = 'food_scan_history_v1_';
  static const String coachCachePrefPrefix = 'food_scan_coach_cache_v1_';
  static const int maxHistoryItems = 30;

  /// Returns empty string when no authenticated user is found so scans NEVER
  /// fall back into a shared 'guest' or 'admin' bucket across accounts.
  Future<String> resolveUserId([String? override]) async {
    final cleanedOverride = override?.trim() ?? '';
    if (cleanedOverride.isNotEmpty && cleanedOverride != 'guest') {
      return cleanedOverride;
    }
    final userId = await SharedPreferencesHelper.getString(AppConstants.userId);
    if (userId != null && userId.trim().isNotEmpty && userId.trim() != 'guest') {
      return userId.trim();
    }
    final token = await SharedPreferencesHelper.getString(AppConstants.token);
    if (token != null && token.trim().isNotEmpty) {
      final extracted = JwtHelper.extractUserId(token)?.trim();
      if (extracted != null && extracted.isNotEmpty && extracted != 'guest') {
        return extracted;
      }
    }
    return '';
  }

  Future<String> historyKey([String? traineeId]) async {
    final suffix = await resolveUserId(traineeId);
    if (suffix.isEmpty) return '';
    return '$historyPrefPrefix$suffix';
  }

  static Future<void> clearAllLocalCaches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keysToRemove = prefs
          .getKeys()
          .where(
            (k) =>
                k.startsWith(historyPrefPrefix) ||
                k.startsWith(coachCachePrefPrefix) ||
                k.startsWith('hydration_logs_v1_') ||
                k.startsWith('food_usual_portions_v1_'),
          )
          .toList();
      for (final k in keysToRemove) {
        await prefs.remove(k);
      }
    } catch (e) {
      log('FoodScanLocalStore.clearAllLocalCaches error: $e');
    }
  }

  String coachCacheKey(String traineeId) => '$coachCachePrefPrefix$traineeId';

  List<FoodScanResult> mergeLocalAndCloud({
    required List<FoodScanResult> local,
    required List<FoodScanResult> cloud,
  }) {
    final byId = <String, FoodScanResult>{};
    for (final item in local) {
      byId[item.id] = item;
    }
    for (final remote in cloud) {
      final existing = byId[remote.id];
      final resolved = (existing?.imagePath != null && remote.imagePath == null)
          ? remote.copyWith(imagePath: existing!.imagePath)
          : remote;
      byId[remote.id] = resolved;
    }

    final merged = byId.values.toList()
      ..sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    return merged.length > maxHistoryItems
        ? merged.sublist(0, maxHistoryItems)
        : merged;
  }

  Future<List<FoodScanResult>> readList(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => FoodScanResult.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      log('FoodScanLocalStore.readList($key) error: $e');
      return const [];
    }
  }

  Future<void> writeList(String key, List<FoodScanResult> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        key,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      log('FoodScanLocalStore.writeList($key) error: $e');
    }
  }
}
