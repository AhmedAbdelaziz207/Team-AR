import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_components.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

/// Unified offline-first Hydration Store shared across FoodScanner,
/// DietDashboardScreen, and AthleticRecord so water logs never get lost.
class HydrationSyncService {
  static const String _prefPrefix = 'team_ar_hydration_v1_';

  final SupabaseClient? _supabaseOverride;
  final StreamController<({String traineeId, double totalMl})> _updatesCtrl =
      StreamController<({String traineeId, double totalMl})>.broadcast();

  HydrationSyncService({SupabaseClient? client}) : _supabaseOverride = client;

  SupabaseClient get _client => _supabaseOverride ?? Supabase.instance.client;

  Stream<({String traineeId, double totalMl})> get updates =>
      _updatesCtrl.stream;

  String _storageKey(String traineeId, String dateKey) =>
      '$_prefPrefix${traineeId}_$dateKey';

  Future<List<HydrationLogEntry>> getTodayEntries(
    String traineeId, {
    bool syncFromCloud = true,
  }) async {
    final rawUid = traineeId.trim();
    if (rawUid.isEmpty || rawUid == 'guest' || rawUid == 'admin') {
      return const [];
    }
    final uid = rawUid;
    final dateKey = formatLocalDateKey(DateTime.now());
    final local = await _readLocal(uid, dateKey);
    if (!syncFromCloud) return local;

    try {
      final res = await _client
          .from('trainee_hydration_logs')
          .select()
          .eq('trainee_id', uid)
          .eq('date_key', dateKey)
          .order('logged_at', ascending: false)
          .limit(50);

      final cloud = (res as List)
          .whereType<Map>()
          .map(
            (r) => HydrationLogEntry.fromJson({
              ...Map<String, dynamic>.from(r),
              'is_synced': true,
            }),
          )
          .toList();

      final byId = <String, HydrationLogEntry>{
        for (final item in local) item.id: item,
        for (final remote in cloud) remote.id: remote,
      };

      final merged = byId.values.toList()
        ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      await _writeLocal(uid, dateKey, merged);
      return merged;
    } catch (e) {
      log('HydrationSyncService.getTodayEntries cloud fallback: $e');
      return local;
    }
  }

  Future<double> getTodayTotalMl(
    String traineeId, {
    bool syncFromCloud = true,
  }) async {
    final entries = await getTodayEntries(
      traineeId,
      syncFromCloud: syncFromCloud,
    );
    return sumEffectiveMl(entries);
  }

  Future<({HydrationLogEntry entry, List<HydrationLogEntry> entries, double totalMl})>
      logWater({
    required String traineeId,
    required double rawVolumeMl,
    DrinkType drinkType = DrinkType.pureWater,
    double? hydrationFactor,
    String labelAr = 'مياه نقيّة',
    String sourceType = 'quick_tap',
    double calories = 0,
    double sugarG = 0,
  }) async {
    final rawUid = traineeId.trim();
    final isPrivateUid =
        rawUid.isNotEmpty && rawUid != 'guest' && rawUid != 'admin';
    final uid = isPrivateUid ? rawUid : 'local_only';
    final now = DateTime.now();
    final dateKey = formatLocalDateKey(now);
    final factor = (hydrationFactor ?? drinkType.defaultHydrationFactor)
        .clamp(0.1, 1.0);
    final effectiveMl = (rawVolumeMl * factor).roundToDouble();

    final entry = HydrationLogEntry(
      id: 'hyd_${now.microsecondsSinceEpoch}',
      traineeId: uid,
      dateKey: dateKey,
      waterMl: effectiveMl,
      rawVolumeMl: rawVolumeMl.roundToDouble(),
      drinkType: drinkType,
      labelAr: labelAr,
      sourceType: sourceType,
      calories: round1(calories),
      sugarG: round1(sugarG),
      loggedAt: now,
      isSynced: false,
    );

    if (!isPrivateUid) {
      return (entry: entry, entries: [entry], totalMl: effectiveMl);
    }

    final current = List<HydrationLogEntry>.from(await _readLocal(uid, dateKey));
    current.insert(0, entry);
    await _writeLocal(uid, dateKey, current);

    final totalMl = sumEffectiveMl(current);
    _updatesCtrl.add((traineeId: uid, totalMl: totalMl));

    try {
      await _client
          .from('trainee_hydration_logs')
          .upsert(entry.toSupabaseUpsert(), onConflict: 'id');
      final synced = entry.copyWith(isSynced: true);
      final updated =
          current.map((e) => e.id == synced.id ? synced : e).toList();
      await _writeLocal(uid, dateKey, updated);
      return (entry: synced, entries: updated, totalMl: totalMl);
    } catch (e) {
      log('HydrationSyncService.logWater cloud warning: $e');
    }

    return (entry: entry, entries: current, totalMl: totalMl);
  }

  Future<({List<HydrationLogEntry> entries, double totalMl})> deleteEntry({
    required String traineeId,
    required String entryId,
  }) async {
    final uid = traineeId.trim().isEmpty ? 'guest' : traineeId.trim();
    final dateKey = formatLocalDateKey(DateTime.now());
    final current = List<HydrationLogEntry>.from(await _readLocal(uid, dateKey))
      ..removeWhere((e) => e.id == entryId);
    await _writeLocal(uid, dateKey, current);

    final totalMl = sumEffectiveMl(current);
    _updatesCtrl.add((traineeId: uid, totalMl: totalMl));

    if (uid != 'guest') {
      try {
        await _client.from('trainee_hydration_logs').delete().eq('id', entryId);
      } catch (e) {
        log('HydrationSyncService.deleteEntry cloud warning: $e');
      }
    }
    return (entries: current, totalMl: totalMl);
  }

  static double sumEffectiveMl(List<HydrationLogEntry> entries) =>
      entries.fold<double>(0, (sum, e) => sum + e.waterMl);

  Future<List<HydrationLogEntry>> _readLocal(
    String traineeId,
    String dateKey,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(traineeId, dateKey));
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => HydrationLogEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeLocal(
    String traineeId,
    String dateKey,
    List<HydrationLogEntry> entries,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey(traineeId, dateKey),
        jsonEncode(entries.take(60).map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }
}
