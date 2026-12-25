import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';

/// Handles deduplication, day ordering, and local caching for V2 workouts.
class WorkoutCacheAndMerger {
  WorkoutCacheAndMerger._();

  static const String _cachePrefix = 'cached_workouts_v2_';

  static const Map<String, int> _dayOrder = {
    'اليوم الأول': 1,
    'اليوم الثاني': 2,
    'اليوم الثالث': 3,
    'اليوم الرابع': 4,
    'اليوم الخامس': 5,
    'اليوم السادس': 6,
    'اليوم السابع': 7,
  };

  /// Consolidates raw Supabase workout rows for a trainee.
  ///
  /// Interactive workouts (containing exercises) always take precedence over
  /// empty PDF-only rows so a stale PDF row never hides assigned exercises.
  static List<WorkoutModel> mergeEffectiveWorkouts(
    List<WorkoutModel> rawWorkouts,
  ) {
    if (rawWorkouts.isEmpty) return const [];

    final sortedRaw = List<WorkoutModel>.from(rawWorkouts)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final interactiveRows = sortedRaw
        .where((w) => w.exercises.isNotEmpty || w.isRestDay)
        .toList();
    final pdfOnlyRows = sortedRaw
        .where(
          (w) =>
              w.exercises.isEmpty &&
              w.pdfAttachmentUrl != null &&
              w.pdfAttachmentUrl!.trim().isNotEmpty,
        )
        .toList();

    if (interactiveRows.isEmpty) {
      return pdfOnlyRows.isNotEmpty ? [pdfOnlyRows.first] : const [];
    }

    final Map<String, WorkoutModel> latestByKey = {};
    for (final workout in interactiveRows) {
      final day = workout.dayOfWeek?.trim();
      final title = workout.title.trim();
      final key = (day != null && day.isNotEmpty)
          ? day
          : (title.isNotEmpty ? title.toLowerCase() : workout.id);
      latestByKey.putIfAbsent(key, () => workout);
    }

    final merged = latestByKey.values.toList();
    merged.sort((a, b) {
      final orderA = _dayOrder[a.dayOfWeek?.trim()] ?? 99;
      final orderB = _dayOrder[b.dayOfWeek?.trim()] ?? 99;
      if (orderA != orderB) return orderA.compareTo(orderB);
      return b.createdAt.compareTo(a.createdAt);
    });

    return merged;
  }

  /// Persists the consolidated workout list for [traineeId] locally.
  static Future<void> saveCache(
    String traineeId,
    List<WorkoutModel> workouts,
  ) async {
    if (traineeId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(workouts.map((w) => w.toCacheJson()).toList());
      await prefs.setString('$_cachePrefix$traineeId', encoded);
    } catch (e) {
      log('WorkoutCacheAndMerger saveCache error: $e');
    }
  }

  /// Loads locally cached workouts for [traineeId], returning an empty list if none.
  static Future<List<WorkoutModel>> loadCache(String traineeId) async {
    if (traineeId.trim().isEmpty) return const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cachePrefix$traineeId');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => WorkoutModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      log('WorkoutCacheAndMerger loadCache error: $e');
      return const [];
    }
  }

  /// Clears cached V2 workouts for [traineeId].
  static Future<void> invalidateCache(String traineeId) async {
    if (traineeId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_cachePrefix$traineeId');
    } catch (e) {
      log('WorkoutCacheAndMerger invalidateCache error: $e');
    }
  }
}
