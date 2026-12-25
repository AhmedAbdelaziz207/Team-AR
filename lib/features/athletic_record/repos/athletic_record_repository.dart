import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/models/coach_record_note_model.dart';
import 'package:team_ar/features/athletic_record/services/athletic_analytics_engine.dart';
import 'package:team_ar/features/diet/repos/meal_log_repository.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/repos/food_scanner_repository.dart';
import 'package:team_ar/features/workout_log/model/workout_session.dart';
import 'package:team_ar/features/workout_log/repos/workout_log_repository.dart';
import 'package:team_ar/features/workout_v2/models/exercise_log_model.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';
import 'package:team_ar/features/workout_v2/repos/workout_repository_v2.dart';

/// Offline-first data repository for the Smart Athletic Record.
/// Safely merges Supabase V2 workout logs, legacy sessions, meal compliance,
/// body check-ins, and coach notes with full graceful fallbacks.
class AthleticRecordRepository {
  final WorkoutRepositoryV2 _workoutRepoV2;
  final WorkoutLogRepository _workoutLogRepo;
  final MealLogRepository _mealLogRepo;
  final FoodScannerRepository _foodScannerRepo;

  static const String _checkinsPrefPrefix = 'athletic_checkins_v1_';
  static const String _notesPrefPrefix = 'athletic_coach_notes_v1_';

  AthleticRecordRepository(
    this._workoutRepoV2,
    this._workoutLogRepo,
    this._mealLogRepo,
    this._foodScannerRepo,
  );

  SupabaseClient get _client => Supabase.instance.client;

  Future<AthleticRecordSummary> loadSummary({
    required String traineeId,
    required String traineeName,
    int? heightCm,
    double? initialWeightKg,
    String? goal,
    bool includeLocalFoodScanner = false,
  }) async {
    final recentScansFuture = _safeGetTraineeFoodScans(
      traineeId,
      includeLocalFallback: includeLocalFoodScanner,
    );

    final results = await Future.wait<Object?>([
      _fetchExerciseNames(traineeId),
      _safeGetV2Logs(traineeId),
      _safeGetLegacySessions(traineeId),
      _safeGetWeeklyMealCounts(traineeId),
      _safeGetV2MealLogsLast7d(traineeId),
      getCheckins(traineeId),
      getCoachNotes(traineeId),
      recentScansFuture,
    ]);

    final recentScans = results[7] as List<FoodScanResult>;
    final todayScannedCalories =
        _foodScannerRepo.computeTodayTotals(recentScans).calories;

    return AthleticAnalyticsEngine.buildSummary(
      traineeId: traineeId,
      traineeName: traineeName,
      heightCm: heightCm,
      initialWeightKg: initialWeightKg,
      goal: goal,
      exerciseNamesById: results[0] as Map<String, String>,
      v2Logs: results[1] as List<ExerciseLogModel>,
      legacySessions: results[2] as List<WorkoutSession>,
      weeklyMealCounts: results[3] as Map<int, int>,
      v2MealLogsLast7d: results[4] as int,
      checkins: results[5] as List<BodyCheckinModel>,
      coachNotes: results[6] as List<CoachRecordNoteModel>,
      todayScannedCalories: todayScannedCalories,
      recentFoodScans: recentScans,
    );
  }

  Future<Map<String, String>> _fetchExerciseNames(String traineeId) async {
    try {
      final List<WorkoutModel> workouts =
          await _workoutRepoV2.getAllWorkoutsForTrainee(traineeId);
      final Map<String, String> names = {};
      for (final w in workouts) {
        for (final ex in w.exercises) {
          if (ex.id.isNotEmpty && ex.name.trim().isNotEmpty) {
            names[ex.id] = ex.name.trim();
          }
        }
      }
      return names;
    } catch (e) {
      log('AthleticRecordRepository._fetchExerciseNames error: $e');
      return const {};
    }
  }

  Future<List<ExerciseLogModel>> _safeGetV2Logs(String traineeId) async {
    try {
      return await _workoutRepoV2.getTraineeHistory(traineeId);
    } catch (e) {
      log('AthleticRecordRepository._safeGetV2Logs error: $e');
      return const [];
    }
  }

  Future<List<WorkoutSession>> _safeGetLegacySessions(String traineeId) async {
    try {
      return await _workoutLogRepo.getSessionsForTrainee(
        userId: traineeId,
        limit: 50,
      );
    } catch (e) {
      log('AthleticRecordRepository._safeGetLegacySessions error: $e');
      return const [];
    }
  }

  Future<Map<int, int>> _safeGetWeeklyMealCounts(String traineeId) async {
    try {
      return await _mealLogRepo.getWeeklyCompliance(traineeId);
    } catch (e) {
      log('AthleticRecordRepository._safeGetWeeklyMealCounts error: $e');
      return const {};
    }
  }

  Future<int> _safeGetV2MealLogsLast7d(String traineeId) async {
    try {
      final cutoff = DateTime.now()
          .subtract(const Duration(days: 7))
          .toIso8601String()
          .split('T')
          .first;
      final res = await _client
          .from('trainee_meal_logs')
          .select('id')
          .eq('trainee_id', traineeId)
          .gte('logged_date', cutoff);
      return (res as List).length;
    } catch (_) {
      return 0;
    }
  }

  Future<List<FoodScanResult>> _safeGetTraineeFoodScans(
    String traineeId, {
    required bool includeLocalFallback,
  }) async {
    try {
      final scans = await _foodScannerRepo.getScansForTrainee(
        traineeId,
        limit: 15,
      );
      if (scans.isNotEmpty) return scans;
      if (includeLocalFallback) {
        return await _foodScannerRepo.getHistory(
          traineeId: traineeId,
          syncFromCloud: false,
        );
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  // ─── Body & Recovery Check-ins ───────────────────────────────

  Future<List<BodyCheckinModel>> getCheckins(String traineeId) {
    return _getMergedItems<BodyCheckinModel>(
      prefKey: '$_checkinsPrefPrefix$traineeId',
      table: 'trainee_body_checkins',
      traineeId: traineeId,
      orderColumn: 'recorded_at',
      limit: 60,
      fromJson: BodyCheckinModel.fromJson,
      toJson: (e) => e.toJson(),
      toInsert: (e) => e.toSupabaseInsert(),
      getId: (e) => e.id,
      isSynced: (e) => e.isSynced,
      getDate: (e) => e.recordedAt,
    );
  }

  Future<BodyCheckinModel> saveBodyCheckin(BodyCheckinModel checkin) {
    return _saveItem<BodyCheckinModel>(
      prefKey: '$_checkinsPrefPrefix${checkin.traineeId}',
      table: 'trainee_body_checkins',
      item: checkin.copyWith(isSynced: false),
      maxLocalCount: 80,
      fromJson: BodyCheckinModel.fromJson,
      toJson: (e) => e.toJson(),
      toInsert: (e) => e.toSupabaseInsert(),
      getId: (e) => e.id,
      getDate: (e) => e.recordedAt,
    );
  }

  Future<void> deleteBodyCheckin(String traineeId, String id) => _deleteItem<BodyCheckinModel>(
        prefKey: '$_checkinsPrefPrefix$traineeId',
        table: 'trainee_body_checkins',
        id: id,
        maxLocalCount: 80,
        fromJson: BodyCheckinModel.fromJson,
        toJson: (e) => e.toJson(),
        getId: (e) => e.id,
        getDate: (e) => e.recordedAt,
      );

  // ─── Coach Record Guidance Notes ──────────────────────────────

  Future<List<CoachRecordNoteModel>> getCoachNotes(String traineeId) {
    return _getMergedItems<CoachRecordNoteModel>(
      prefKey: '$_notesPrefPrefix$traineeId',
      table: 'coach_record_notes',
      traineeId: traineeId,
      orderColumn: 'created_at',
      limit: 40,
      fromJson: CoachRecordNoteModel.fromJson,
      toJson: (e) => e.toJson(),
      toInsert: (e) => e.toSupabaseInsert(),
      getId: (e) => e.id,
      isSynced: (e) => e.isSynced,
      getDate: (e) => e.createdAt,
    );
  }

  Future<CoachRecordNoteModel> saveCoachNote(CoachRecordNoteModel note) {
    return _saveItem<CoachRecordNoteModel>(
      prefKey: '$_notesPrefPrefix${note.traineeId}',
      table: 'coach_record_notes',
      item: note.copyWith(isSynced: false),
      maxLocalCount: 50,
      fromJson: CoachRecordNoteModel.fromJson,
      toJson: (e) => e.toJson(),
      toInsert: (e) => e.toSupabaseInsert(),
      getId: (e) => e.id,
      getDate: (e) => e.createdAt,
    );
  }

  Future<void> deleteCoachNote(String traineeId, String id) => _deleteItem<CoachRecordNoteModel>(
        prefKey: '$_notesPrefPrefix$traineeId',
        table: 'coach_record_notes',
        id: id,
        maxLocalCount: 50,
        fromJson: CoachRecordNoteModel.fromJson,
        toJson: (e) => e.toJson(),
        getId: (e) => e.id,
        getDate: (e) => e.createdAt,
      );

  // ─── Shared Offline-First Sync Helpers ────────────────────────

  Future<List<T>> _getMergedItems<T>({
    required String prefKey,
    required String table,
    required String traineeId,
    required String orderColumn,
    required int limit,
    required T Function(Map<String, dynamic>) fromJson,
    required Map<String, dynamic> Function(T) toJson,
    required Map<String, dynamic> Function(T) toInsert,
    required String Function(T) getId,
    required bool Function(T) isSynced,
    required DateTime Function(T) getDate,
  }) async {
    final local = await _loadLocalList(prefKey, fromJson, getDate);
    try {
      final res = await _client
          .from(table)
          .select()
          .eq('trainee_id', traineeId)
          .order(orderColumn, ascending: false)
          .limit(limit);

      final cloud = (res as List)
          .whereType<Map>()
          .map((m) => fromJson({...Map<String, dynamic>.from(m), 'is_synced': true}))
          .toList();

      final cloudIds = cloud.map(getId).toSet();
      final unsynced = local.where((l) => !isSynced(l) && !cloudIds.contains(getId(l))).toList();
      final List<T> stillUnsynced = [];
      for (final item in unsynced) {
        final synced = await _trySyncToCloud(table, item, toInsert, fromJson);
        if (synced != null) {
          cloud.add(synced);
        } else {
          stillUnsynced.add(item);
        }
      }

      final merged = [...cloud, ...stillUnsynced]..sort((a, b) => getDate(b).compareTo(getDate(a)));
      await _saveLocalList(prefKey, merged, limit + 20, toJson);
      return merged;
    } catch (e) {
      log('AthleticRecordRepository.$table offline fallback: $e');
      return local;
    }
  }

  Future<T> _saveItem<T>({
    required String prefKey,
    required String table,
    required T item,
    required int maxLocalCount,
    required T Function(Map<String, dynamic>) fromJson,
    required Map<String, dynamic> Function(T) toJson,
    required Map<String, dynamic> Function(T) toInsert,
    required String Function(T) getId,
    required DateTime Function(T) getDate,
  }) async {
    final current = List<T>.of(await _loadLocalList<T>(prefKey, fromJson, getDate));
    final pendingId = getId(item);
    current.removeWhere((e) => getId(e) == pendingId);
    current.insert(0, item);
    await _saveLocalList(prefKey, current, maxLocalCount, toJson);

    final synced = await _trySyncToCloud(table, item, toInsert, fromJson);
    if (synced != null) {
      final updated = List<T>.of(await _loadLocalList<T>(prefKey, fromJson, getDate));
      final syncedId = getId(synced);
      updated.removeWhere((e) => getId(e) == pendingId || getId(e) == syncedId);
      updated.insert(0, synced);
      await _saveLocalList(prefKey, updated, maxLocalCount, toJson);
      return synced;
    }
    return item;
  }

  Future<T?> _trySyncToCloud<T>(
    String table,
    T item,
    Map<String, dynamic> Function(T) toInsert,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final res = await _client.from(table).upsert(toInsert(item)).select().single();
      return fromJson({...Map<String, dynamic>.from(res), 'is_synced': true});
    } catch (e) {
      log('AthleticRecordRepository.sync($table) fallback: $e');
      return null;
    }
  }

  Future<void> _deleteItem<T>({
    required String prefKey,
    required String table,
    required String id,
    required int maxLocalCount,
    required T Function(Map<String, dynamic>) fromJson,
    required Map<String, dynamic> Function(T) toJson,
    required String Function(T) getId,
    required DateTime Function(T) getDate,
  }) async {
    final current = List<T>.of(await _loadLocalList<T>(prefKey, fromJson, getDate));
    current.removeWhere((e) => getId(e) == id);
    await _saveLocalList(prefKey, current, maxLocalCount, toJson);
    try {
      await _client.from(table).delete().eq('id', id);
    } catch (e) {
      log('AthleticRecordRepository.delete($table) fallback: $e');
    }
  }

  Future<List<T>> _loadLocalList<T>(
    String prefKey,
    T Function(Map<String, dynamic>) fromJson,
    DateTime Function(T) getDate,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => getDate(b).compareTo(getDate(a)));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveLocalList<T>(
    String prefKey,
    List<T> list,
    int maxCount,
    Map<String, dynamic> Function(T) toJson,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefKey,
        jsonEncode(list.take(maxCount).map(toJson).toList()),
      );
    } catch (_) {}
  }
}
