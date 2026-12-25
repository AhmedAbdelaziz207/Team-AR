import 'dart:convert';
import 'dart:developer';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/diet_plan_model.dart';
import '../models/meal_ingredient_model.dart';
import '../models/meal_model.dart';

class DietRepositoryV2 {
  final SupabaseClient? _supabase;

  DietRepositoryV2([SupabaseClient? client]) : _supabase = client;

  SupabaseClient get _client => _supabase ?? Supabase.instance.client;

  static const String _cachePrefix = 'cached_diet_plan_v2_';

  /// جلب الخطة الغذائية النشطة للمتدرب مع الوجبات ومكوناتها وحالة استهلاك اليوم
  Future<DietPlanModel?> getDietPlanForTrainee(String traineeId) async {
    try {
      final res = await fetchDietPlanForTraineeWithStatus(traineeId);
      return res.plan;
    } catch (e) {
      log('Error getting diet plan for trainee: $e');
      return null;
    }
  }

  /// يجلب الخطة الغذائية باستعلام واحد مترابط مع كاش محلي، ويرمي الخطأ إذا فشل
  /// الاتصال ولا توجد خطة محفوظة مسبقاً.
  Future<({DietPlanModel? plan, bool isFromCache})>
      fetchDietPlanForTraineeWithStatus(String traineeId) async {
    try {
      final planRes = await _client
          .from('diet_plans')
          .select('*, meals(*, meal_ingredients(*))')
          .eq('trainee_id', traineeId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (planRes == null) {
        return (plan: null, isFromCache: false);
      }

      final basePlan =
          DietPlanModel.fromJson(Map<String, dynamic>.from(planRes));

      final now = DateTime.now();
      final todayStart =
          DateTime(now.year, now.month, now.day).toIso8601String();
      final todayEnd =
          DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

      Set<String> consumedMealIds = {};
      try {
        final logsRes = await _client
            .from('trainee_meal_logs')
            .select('meal_id, is_consumed')
            .eq('trainee_id', traineeId)
            .gte('logged_at', todayStart)
            .lte('logged_at', todayEnd);

        consumedMealIds = (logsRes as List)
            .where((l) => (l['is_consumed'] as bool?) == true)
            .map((l) => l['meal_id'].toString())
            .toSet();
      } catch (e) {
        log('Warning fetching meal logs for $traineeId: $e');
      }

      final hydratedMeals = basePlan.meals
          .map((m) => m.copyWith(isConsumed: consumedMealIds.contains(m.id)))
          .toList();
      final hydratedPlan = basePlan.copyWith(meals: hydratedMeals);

      await _saveCache(traineeId, hydratedPlan);
      return (plan: hydratedPlan, isFromCache: false);
    } catch (e) {
      log('DietRepositoryV2 network error for $traineeId: $e');
      final cached = await _loadCache(traineeId);
      if (cached != null) {
        return (plan: cached, isFromCache: true);
      }
      rethrow;
    }
  }

  Future<void> _saveCache(String traineeId, DietPlanModel plan) async {
    if (traineeId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_cachePrefix$traineeId',
        jsonEncode(plan.toCacheJson()),
      );
    } catch (e) {
      log('DietRepositoryV2 saveCache error: $e');
    }
  }

  Future<DietPlanModel?> _loadCache(String traineeId) async {
    if (traineeId.trim().isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cachePrefix$traineeId');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return DietPlanModel.fromJson(Map<String, dynamic>.from(decoded));
      }
      return null;
    } catch (e) {
      log('DietRepositoryV2 loadCache error: $e');
      return null;
    }
  }

  /// تسجيل أو إلغاء استهلاك وجبة اليوم
  Future<bool> toggleMealConsumed({
    required String mealId,
    required String traineeId,
    required bool isConsumed,
  }) async {
    try {
      final now = DateTime.now();
      final todayStart =
          DateTime(now.year, now.month, now.day).toIso8601String();
      final todayEnd =
          DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

      // فحص هل مسجلة مسبقاً اليوم
      final existing = await _client
          .from('trainee_meal_logs')
          .select()
          .eq('meal_id', mealId)
          .eq('trainee_id', traineeId)
          .gte('logged_at', todayStart)
          .lte('logged_at', todayEnd)
          .maybeSingle();

      if (existing != null) {
        await _client
            .from('trainee_meal_logs')
            .update({'is_consumed': isConsumed}).eq('id', existing['id']);
      } else {
        await _client.from('trainee_meal_logs').insert({
          'meal_id': mealId,
          'trainee_id': traineeId,
          'is_consumed': isConsumed,
          'logged_at': now.toIso8601String(),
        });
      }

      return true;
    } catch (e) {
      log('Error toggling meal consumed: $e');
      return false;
    }
  }

  /// إنشاء خطة غذائية جديدة من المدرب
  Future<String?> createDietPlan(DietPlanModel plan) async {
    try {
      final res = await _client
          .from('diet_plans')
          .insert(plan.toJson())
          .select('id')
          .single();

      return res['id'] as String?;
    } catch (e) {
      log('Error creating diet plan: $e');
      return null;
    }
  }

  /// إضافة وجبة مع مكوناتها
  Future<bool> addMealWithIngredients({
    required MealModel meal,
    required List<MealIngredientModel> ingredients,
  }) async {
    try {
      final mealRes = await _client
          .from('meals')
          .insert(meal.toJson())
          .select('id')
          .single();

      final mealId = mealRes['id'] as String;

      if (ingredients.isNotEmpty) {
        final ingredientsData = ingredients.map((i) {
          final json = i.toJson();
          json['meal_id'] = mealId;
          return json;
        }).toList();

        await _client.from('meal_ingredients').insert(ingredientsData);
      }

      return true;
    } catch (e) {
      log('Error adding meal with ingredients: $e');
      return false;
    }
  }

  /// حذف خطة غذائية كاملة مع وجباتها ومكوناتها
  Future<bool> deleteDietPlan(String planId) async {
    try {
      final mealsRes =
          await _client.from('meals').select('id').eq('diet_plan_id', planId);

      for (final m in (mealsRes as List)) {
        final mId = m['id'] as String;
        await _client.from('meal_ingredients').delete().eq('meal_id', mId);
        await _client.from('trainee_meal_logs').delete().eq('meal_id', mId);
      }

      await _client.from('meals').delete().eq('diet_plan_id', planId);
      await _client.from('diet_plans').delete().eq('id', planId);
      log('✅ [DietRepositoryV2] Diet plan deleted: $planId');
      return true;
    } catch (e) {
      log('❌ [DietRepositoryV2] Error deleting diet plan: $e');
      return false;
    }
  }

  /// حذف وجبة مفردة مع مكوناتها
  Future<bool> deleteMeal(String mealId) async {
    try {
      await _client.from('meal_ingredients').delete().eq('meal_id', mealId);
      await _client.from('trainee_meal_logs').delete().eq('meal_id', mealId);
      await _client.from('meals').delete().eq('id', mealId);
      log('✅ [DietRepositoryV2] Meal deleted: $mealId');
      return true;
    } catch (e) {
      log('❌ [DietRepositoryV2] Error deleting meal: $e');
      return false;
    }
  }

  /// حذف كافة الخطط الغذائية لمتدرب
  Future<bool> deleteDietPlanForTrainee(String traineeId) async {
    try {
      final plans = await _client
          .from('diet_plans')
          .select('id')
          .eq('trainee_id', traineeId);

      for (final p in (plans as List)) {
        await deleteDietPlan(p['id'] as String);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_cachePrefix$traineeId');
      return true;
    } catch (e) {
      log('❌ [DietRepositoryV2] Error deleting all diets for trainee: $e');
      return false;
    }
  }
}
