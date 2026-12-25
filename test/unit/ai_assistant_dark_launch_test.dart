import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';

void main() {
  group('AiFeatureFlagsSnapshot (Fail-Closed Dark Launch)', () {
    test('defaults to 100% OFF across all 17 features on both platforms', () {
      const snap = AiFeatureFlagsSnapshot.allOff;
      expect(snap.killSwitch, isTrue);
      expect(snap.enabledAndroid, isFalse);
      expect(snap.enabledIos, isFalse);
      expect(snap.rolloutPercent, 0);
      expect(snap.allowedUserIds, isEmpty);
      expect(snap.isAnyEnabled(isIos: false, userId: 'coach_1'), isFalse);
      expect(snap.isAnyEnabled(isIos: true, userId: 'coach_1'), isFalse);
      expect(snap.isAnyTraineeEnabled(isIos: false, userId: 't_1'), isFalse);
      for (final flag in AiFeatureFlag.values) {
        expect(snap.isEnabled(flag, isIos: false, userId: 'coach_1'), isFalse);
        expect(snap.isEnabled(flag, isIos: true, userId: 'coach_1'), isFalse);
      }
    });

    test('kill_switch=true overrides even allowed_user_ids and 100% rollout', () {
      final snap = AiFeatureFlagsSnapshot.fromJson({
        'kill_switch': true,
        'ai_enabled_android': true,
        'ai_enabled_ios': true,
        'rollout_percent': 100,
        'allowed_user_ids': ['reviewer_1'],
        'flags': {'ai_suggest_reply': true, 'ai_voice_commands': true},
      });
      expect(
        snap.isEnabled(
          AiFeatureFlag.suggestReply,
          isIos: true,
          userId: 'reviewer_1',
        ),
        isFalse,
      );
      expect(snap.isAnyEnabled(isIos: false, userId: 'reviewer_1'), isFalse);
    });

    test('allowed_user_ids opens preview strictly for coach/reviewer account', () {
      final snap = AiFeatureFlagsSnapshot.fromJson({
        'kill_switch': false,
        'ai_enabled_android': true,
        'ai_enabled_ios': true,
        'rollout_percent': 0,
        'allowed_user_ids': ['coach_vip', 'apple_reviewer'],
        'flags': {
          'ai_suggest_reply': true,
          'ai_voice_commands': true,
          'ai_metrics': false,
        },
      });
      expect(
        snap.isEnabled(
          AiFeatureFlag.suggestReply,
          isIos: true,
          userId: 'apple_reviewer',
        ),
        isTrue,
      );
      expect(
        snap.isEnabled(
          AiFeatureFlag.suggestReply,
          isIos: true,
          userId: 'normal_trainee_99',
        ),
        isFalse,
      );
      expect(
        snap.isEnabled(
          AiFeatureFlag.metricsQa,
          isIos: true,
          userId: 'apple_reviewer',
        ),
        isFalse,
      );
    });

    test('platform switches isolate Android from iOS cleanly', () {
      final snap = AiFeatureFlagsSnapshot.fromJson({
        'kill_switch': false,
        'ai_enabled_android': true,
        'ai_enabled_ios': false,
        'rollout_percent': 100,
        'flags': {'ai_weekly_summary': true},
      });
      expect(
        snap.isEnabled(
          AiFeatureFlag.weeklySummary,
          isIos: false,
          userId: 'u1',
        ),
        isTrue,
      );
      expect(
        snap.isEnabled(
          AiFeatureFlag.weeklySummary,
          isIos: true,
          userId: 'u1',
        ),
        isFalse,
      );
    });

    test('deterministic rollout bucket stays stable across calls', () {
      final b1 = AiFeatureFlagsSnapshot.deterministicBucket('user_abc_123');
      final b2 = AiFeatureFlagsSnapshot.deterministicBucket('user_abc_123');
      expect(b1, equals(b2));
      expect(b1, inInclusiveRange(0, 99));
    });

    test('expired cache triggers fail-closed refresh', () {
      final old = AiFeatureFlagsSnapshot.fromJson(
        {
          'kill_switch': false,
          'ai_enabled_android': true,
          'rollout_percent': 100,
          'flags': {'ai_suggest_reply': true},
        },
        fetchedAtOverride: DateTime.now().toUtc().subtract(
              const Duration(hours: 25),
            ),
      );
      expect(old.isCacheExpired, isTrue);
    });

    test('JSON round-trip preserves allowlist, thresholds, and 17 flag keys', () {
      expect(AiFeatureFlag.values.length, 17);
      final original = AiFeatureFlagsSnapshot.fromJson({
        'kill_switch': false,
        'ai_enabled_android': true,
        'ai_enabled_ios': true,
        'rollout_percent': 25,
        'allowed_user_ids': ['u_a'],
        'inactivity_hours': 72,
        'high_risk_days': 10,
        'medium_risk_days': 5,
        'flags': {'ai_faq_auto_reply': true},
      });
      final roundTrip = AiFeatureFlagsSnapshot.fromJson(original.toJson());
      expect(roundTrip.allowedUserIds, contains('u_a'));
      expect(roundTrip.inactivityHours, 72);
      expect(roundTrip.highRiskDays, 10);
      expect(roundTrip.mediumRiskDays, 5);
      expect(roundTrip.flags['ai_faq_auto_reply'], isTrue);
    });
  });

  group('AI Domain Models & Safety Defaults', () {
    test('nutrition draft always retains mandatory legal disclaimer', () {
      final draft = AiNutritionPlanDraft.fromJson({
        'goal': 'تخسيس',
        'target_calories': 1950,
        'meals': [
          {
            'title': 'الفطار',
            'items': ['شوفان', 'بيض'],
          },
        ],
      });
      expect(draft.disclaimerAr, contains('اقتراح'));
      expect(draft.disclaimerAr, contains('مختص'));
      expect(draft.meals.first.items.length, 2);
    });

    test('plan diff revision transitions cleanly from pending to applied', () {
      final rev = AiPlanDiffRevision.fromJson({
        'revision_id': 'rev_1',
        'plan_type': 'nutrition',
        'summary_ar': 'تقليل السعرات 200',
        'before': {'target_calories': 2200},
        'after': {'target_calories': 2000},
      });
      expect(rev.status, 'pending');
      expect(rev.copyWith(status: 'applied').status, 'applied');
      expect(rev.copyWith(status: 'undone').status, 'undone');
    });

    test('trainee status model includes explicit adherence definition note', () {
      final status = AiTraineeStatusData.fromJson({
        'trainee_id': 't1',
        'trainee_name': 'أحمد',
        'adherence_pct': 75,
        'completed_workouts': 12,
        'planned_workouts': 16,
      });
      expect(status.definitionNote, contains('4 أسابيع'));
      expect(status.adherencePct, 75);
    });
  });
}
