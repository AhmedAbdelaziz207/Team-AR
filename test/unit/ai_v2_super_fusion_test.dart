import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_fusion_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/macro_rescue_service.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';
import 'package:team_ar/features/food_scanner/services/verified_egyptian_dishes_catalog.dart';

void main() {
  group('Team-AR x KORVIA Super-Fusion — Food & Macro Rescue Engines', () {
    test('expanded VerifiedArabicFoodDb contains >= 110 unique items', () {
      expect(VerifiedArabicFoodDb.entries.length, greaterThanOrEqualTo(110));
      final ids = VerifiedArabicFoodDb.entries.map((e) => e.id).toSet();
      expect(ids.length, equals(VerifiedArabicFoodDb.entries.length));
      expect(
        VerifiedArabicFoodDb.search('ملوخية').isNotEmpty,
        isTrue,
      );
      expect(
        VerifiedArabicFoodDb.search('حواوشي').isNotEmpty,
        isTrue,
      );
    });

    test('hidden-calorie clarifying chips match Egyptian dish types', () {
      final foulChips =
          VerifiedEgyptianDishesCatalog.buildHiddenCalorieChips('فول مدمس');
      expect(foulChips.any((c) => c.id == 'chip_oil_1tsp'), isTrue);

      final paneChips =
          VerifiedEgyptianDishesCatalog.buildHiddenCalorieChips('فراخ بانيه مقلية');
      expect(paneChips.any((c) => c.id == 'chip_airfried'), isTrue);

      final waterChips = VerifiedEgyptianDishesCatalog.buildHiddenCalorieChips(
        'كوب مياه',
        isDrink: true,
      );
      expect(waterChips, isEmpty);
    });

    test('extractTopHabitualMeals ranks recurring meals in O(N) and skips water', () {
      final foul = VerifiedArabicFoodDb.search('فول مدمس').first.toVerifiedScanResult();
      final chicken = VerifiedArabicFoodDb.search('صدر دجاج مشوي').first.toVerifiedScanResult();
      final water = VerifiedArabicFoodDb.search('كوب مياه').first.toVerifiedScanResult();

      final top = MacroRescueService.extractTopHabitualMeals([
        water,
        water,
        water,
        chicken,
        foul,
        foul,
        foul,
        chicken,
      ]);
      expect(top.length, 2);
      expect(top.first.occurrences, 3);
      expect(top.first.template.mealNameAr, foul.mealNameAr);
      expect(top[1].occurrences, 2);
    });

    test('buildRescueOptions returns 3 deterministic Egyptian options closing protein', () {
      const ctx = TraineeDietContext(
        traineeId: 't_1',
        targetCalories: 2200,
        targetProteinG: 160,
        consumedCaloriesToday: 1680,
        consumedProteinToday: 115,
      );
      final opts = MacroRescueService.buildRescueOptions(
        todayTotals: const DailyScannedNutritionSummary(),
        dietContext: ctx,
      );
      expect(opts.length, 3);
      for (final o in opts) {
        expect(o.totalCalories, greaterThan(120));
        expect(o.totalProteinG, greaterThanOrEqualTo(20));
      }
    });
  });

  group('Team-AR x KORVIA Super-Fusion — Evidence, Coach DNA & Triage', () {
    test('EvidenceEnvelope deserializes cleanly inside TraineeStatusData', () {
      final status = AiTraineeStatusData.fromJson({
        'trainee_id': 't_9',
        'trainee_name': 'كريم',
        'adherence_pct': 82,
        'completed_workouts': 13,
        'planned_workouts': 16,
        'evidence': {
          'period_days': 28,
          'data_points_count': 17,
          'metrics_used': ['exercise_logs', 'trainee_meal_logs'],
          'confidence': 'high',
          'limitations': '',
          'is_insufficient_data': false,
          'workouts_7d': 4,
          'meals_logged_7d': 4,
        },
      });
      expect(status.evidence, isNotNull);
      expect(status.evidence!.confidenceLabelAr, 'دليل قوي');
      expect(status.evidence!.dataPointsCount, 17);
    });

    test('Hybrid Coach DNA distinguishes auto-extracted proposed rules', () {
      final proposed = AiCoachDnaRuleItem.fromJson({
        'id': 'r1',
        'category': 'communication',
        'rule_text': 'ردود مصرية مختصرة ومشجعة',
        'source': 'auto_extracted',
        'evidence_count': 4,
        'status': 'proposed',
      });
      expect(proposed.isAutoProposed, isTrue);

      final active = AiCoachDnaRuleItem.fromJson({
        'id': 'r2',
        'category': 'training',
        'rule_text': 'الدمبل قبل البار للمبتدئين',
        'source': 'manual',
        'status': 'active',
      });
      expect(active.isAutoProposed, isFalse);
    });

    test('Friday Triage Card parses pending requests and evidence', () {
      final card = AiFridayTriageCardData.fromJson({
        'trainee_id': 't_2',
        'trainee_name': 'محمود',
        'adherence_pct': 55,
        'days_inactive': 5,
        'level_label': 'متوسط',
        'focus_area': 'الاستمرارية',
        'draft_coach_message': 'طمّني عليك يا محمود',
        'evidence': {'period_days': 28, 'data_points_count': 6, 'confidence': 'medium'},
        'pending_requests': [
          {
            'id': 'req_1',
            'trainee_id': 't_2',
            'trainee_name': 'محمود',
            'request_type': 'workout_swap',
            'title': 'استبدال تمرين السكوات بالبار',
            'details': 'إجهاد خفيف',
            'status': 'pending',
          },
        ],
      });
      expect(card.pendingRequests.length, 1);
      expect(card.pendingRequests.first.requestType, 'workout_swap');
      expect(card.evidence!.confidenceLabelAr, 'دليل متوسط');
    });
  });
}
