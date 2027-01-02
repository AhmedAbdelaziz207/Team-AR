import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_composer.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_welcome_view.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';

Widget _wrapRtlSmallLarge(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      builder: (_, __) => MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(1.5),
        ),
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              backgroundColor: AiCopilotTokens.canvas,
              body: child,
            ),
          ),
        ),
      ),
    );

void main() {
  group('AiTraineeProfileSummary & Turn Parser', () {
    test('extracts full real trainee body/injury/allergy profile from TraineeModel', () {
      final model = TraineeModel(
        id: 't_101',
        userName: 'ahmed_ali',
        name: 'أحمد علي',
        email: 'a@b.com',
        long: 180,
        weight: 86,
        age: 27,
        gender: 'male',
        aimOfJoin: 'تخسيس',
        numberOfDays: 4,
        numberOfMeals: 4,
        anyPains: 'الركبة اليسرى',
        allergyOfFood: 'ألبان',
        foodSystem: 'متوازن',
        startPackage: DateTime(2027, 1, 1),
        endPackage: DateTime(2027, 2, 1),
        duration: 30,
        oldPrice: 500,
        newPrice: 700,
      );

      final summary = AiTraineeProfileSummary.fromModel(model);
      expect(summary.id, 't_101');
      expect(summary.weightKg, 86.0);
      expect(summary.heightCm, 180);
      expect(summary.age, 27);
      expect(summary.trainingDays, 4);
      expect(summary.pains, 'الركبة اليسرى');
      expect(summary.allergies, 'ألبان');
      expect(summary.hasCompleteNutritionProfile, isTrue);
      expect(summary.toJson()['weight_kg'], 86.0);
    });

    test('parses mifflin nutrition draft and missing_plan_inputs cards', () {
      final nut = AiCopilotTurnResult.fromJson({
        'answer': 'جهزت مسودة التغذية',
        'intent': 'nutrition_plan',
        'card_type': 'nutrition_draft',
        'selected_trainee': {'id': 't_1', 'name': 'محمود'},
        'card_payload': {
          'goal': 'تخسيس',
          'calculation_method': 'mifflin_st_jeor',
          'target_calories': 2100,
          'target_protein_g': 160,
          'target_carbs_g': 220,
          'target_fat_g': 60,
          'meals': [
            {
              'title': 'وجبة 1 - الفطار',
              'items': ['بيض مسلوق (3 بيضات)'],
            }
          ],
        },
      });
      expect(nut.selectedTrainee?.name, 'محمود');
      expect(nut.message.card, isA<CopilotNutritionDraftCard>());
      final card = nut.message.card as CopilotNutritionDraftCard;
      expect(card.calculationMethod, 'mifflin_st_jeor');
      expect(card.draft.targetCalories, 2100);

      final missing = AiCopilotTurnResult.fromJson({
        'answer': 'مش هخمن وزن وهمي!',
        'intent': 'nutrition_plan',
        'card_type': 'missing_plan_inputs',
        'card_payload': {
          'plan_type': 'nutrition',
          'missing_fields': ['weight_kg', 'goal'],
        },
      });
      expect(missing.message.card, isA<CopilotMissingPlanInputsCard>());
    });
  });

  group('Unified Copilot UI (Coach vs Trainee, 320x568 @ 1.5x RTL)', () {
    testWidgets('Coach welcome view speaks to coach with team actions and zero overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      String tapped = '';
      await tester.pumpWidget(
        _wrapRtlSmallLarge(
          AiCopilotWelcomeView(
            isCoach: true,
            displayName: 'كريم',
            teamCount: 18,
            onPromptTap: (p) => tapped = p,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('أهلاً يا كابتن كريم'), findsOneWidget);
      expect(find.textContaining('18 متدرب'), findsOneWidget);
      expect(find.text('مين محتاج متابعة دلوقتي؟'), findsOneWidget);

      await tester.tap(find.text('مين محتاج متابعة دلوقتي؟'));
      await tester.pump();
      expect(tapped, contains('متابعة'));
    });

    testWidgets('Trainee welcome view & composer hide coach tools and FAQ when disabled', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapRtlSmallLarge(
          Column(
            children: [
              Expanded(
                child: AiCopilotWelcomeView(
                  isCoach: false,
                  displayName: 'سارة',
                  teamCount: 0,
                  onPromptTap: (_) {},
                ),
              ),
              AiCopilotComposer(
                controller: ctrl,
                isCoach: false,
                isSending: false,
                showFaqToggle: false,
                onSend: () {},
                onVoiceTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('كوتشك الشخصي'), findsOneWidget);
      expect(find.text('أرقام واشتراكات الشهر'), findsNothing);
      expect(find.textContaining('إجابات الكابتن'), findsNothing);
    });
  });
}
