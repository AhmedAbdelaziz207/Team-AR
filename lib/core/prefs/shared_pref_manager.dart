import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/services/background_task_service.dart';
import 'package:team_ar/core/utils/app_constants.dart';

class SharedPreferencesHelper {
  static Future<void> setData(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();

    if (value is String) {
      await prefs.setString(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is double) {
      await prefs.setDouble(key, value);
    } else {
      throw UnsupportedError("Unsupported value type: ${value.runtimeType}");
    }
  }

  static Future<bool> getBool(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? false;
  }

  static Future<void> setString(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final result = await prefs.setString(key, value);
      if (result) {
      } else {}
    } catch (e) {
      rethrow;
    }
  }

  static Future<String?> getString(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(key);
      return value;
    } catch (e) {
      return null;
    }
  }

  static Future<int?> getInt(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(key);
  }

  static Future<double?> getDouble(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(key);
  }

  static Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }

  static Future<void> removeAll() async {
    try {
      await BackgroundTaskService.cancel();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    // Selective removal: preserve persistent admin workout template library
    // keys (coach_custom_workout_templates_v2, coach_hidden_templates_v2,
    // coach_pending_template_sync_v2) and app language across logout/login.
    await prefs.remove(AppConstants.token);
    await prefs.remove(AppConstants.userId);
    await prefs.remove(AppConstants.userRole);
    await prefs.remove(AppConstants.userDiet);
    await prefs.remove(AppConstants.dataCompleted);
    await prefs.remove('is_real_admin');
    await prefs.remove('last_follow_up_notification_time');
    await prefs.remove('cached_new_trainees_v1');
    await prefs.remove('cached_all_trainees_v1');
    await prefs.remove('cached_expiring_trainees_v1');
    await prefs.remove(AppConstants.trainerId);
    await prefs.remove(AppConstants.trainerName);
    await prefs.remove(AppConstants.trainerEmail);
    await prefs.remove('team_ar_ai_flags_snapshot_v1');

    // Purge per-user private food scanner, hydration, and AI coach caches on logout
    // so the next account on the same device never sees previous private records.
    final privateKeys = prefs
        .getKeys()
        .where(
          (k) =>
              k.startsWith('food_scan_history_v1_') ||
              k.startsWith('food_scan_coach_cache_v1_') ||
              k.startsWith('team_ar_hydration_v1_') ||
              k.startsWith('hydration_logs_v1_') ||
              k.startsWith('coach_ai_style_') ||
              k.startsWith('coach_ai_welcome_sent_'),
        )
        .toList();
    for (final k in privateKeys) {
      await prefs.remove(k);
    }
  }
}
