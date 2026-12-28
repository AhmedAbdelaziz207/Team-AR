import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/food_scanner/services/food_ai_learning_service.dart';

/// Persisted user-calibrated portion for a specific dish or ingredient.
class UsualPortionEntry {
  final String foodKey;
  final String displayNameAr;
  final double grams;
  final int count;
  final DateTime updatedAt;

  const UsualPortionEntry({
    required this.foodKey,
    required this.displayNameAr,
    required this.grams,
    this.count = 1,
    required this.updatedAt,
  });

  factory UsualPortionEntry.fromJson(Map<String, dynamic> json) =>
      UsualPortionEntry(
        foodKey: json['food_key']?.toString() ?? '',
        displayNameAr: json['display_name_ar']?.toString() ?? '',
        grams: (json['grams'] as num?)?.toDouble() ?? 0,
        count: (json['count'] as num?)?.toInt() ?? 1,
        updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'food_key': foodKey,
        'display_name_ar': displayNameAr,
        'grams': grams,
        'count': count,
        'updated_at': updatedAt.toIso8601String(),
      };
}

/// Offline-first per-user memory of "usual portion" grams.
/// Remembers calibrated ingredient weights across restarts with O(1) lookups.
class UsualPortionStore {
  static const String prefPrefix = 'food_usual_portions_v1_';
  static const int maxEntries = 80;

  String _keyFor(String userId) {
    final clean = userId.trim();
    return clean.isEmpty ? '' : '$prefPrefix$clean';
  }

  Future<Map<String, UsualPortionEntry>> load(String userId) async {
    final key = _keyFor(userId);
    if (key.isEmpty) return const {};
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, UsualPortionEntry>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          final parsed = UsualPortionEntry.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (parsed.foodKey.isNotEmpty && parsed.grams > 0) {
            out[parsed.foodKey] = parsed;
          }
        }
      }
      return out;
    } catch (e) {
      log('UsualPortionStore.load error: $e');
      return const {};
    }
  }

  Future<Map<String, UsualPortionEntry>> recordPortions({
    required String userId,
    required List<({String nameAr, double grams})> items,
  }) async {
    final key = _keyFor(userId);
    if (key.isEmpty || items.isEmpty) return const {};
    final map = Map<String, UsualPortionEntry>.from(await load(userId));
    final now = DateTime.now();

    for (final item in items) {
      if (item.grams < 5 || item.grams > 3000) continue;
      final foodKey = FoodAiLearningService.normalizeFoodKey(item.nameAr);
      if (foodKey.length < 2) continue;
      final existing = map[foodKey];
      final blendedGrams = existing == null
          ? item.grams
          // Recent calibration gets stronger weight (70%) so user habits adapt fast.
          : (existing.grams * 0.3 + item.grams * 0.7);
      map[foodKey] = UsualPortionEntry(
        foodKey: foodKey,
        displayNameAr: item.nameAr,
        grams: (blendedGrams * 2).roundToDouble() / 2,
        count: (existing?.count ?? 0) + 1,
        updatedAt: now,
      );
    }

    // Evict least-recently updated entries if store grows beyond maxEntries.
    if (map.length > maxEntries) {
      final sorted = map.values.toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      map
        ..clear()
        ..addEntries(sorted.take(maxEntries).map((e) => MapEntry(e.foodKey, e)));
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        key,
        jsonEncode(map.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (e) {
      log('UsualPortionStore.recordPortions error: $e');
    }
    return map;
  }

  /// O(1) lookup for a dish or ingredient's remembered usual portion.
  static UsualPortionEntry? findFor(
    Map<String, UsualPortionEntry> store,
    String nameAr,
  ) {
    if (store.isEmpty) return null;
    final key = FoodAiLearningService.normalizeFoodKey(nameAr);
    return key.length < 2 ? null : store[key];
  }

  static Future<void> clearForAllUsers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(prefPrefix)).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}
