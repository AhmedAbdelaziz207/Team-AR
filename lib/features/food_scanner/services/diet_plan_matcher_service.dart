import 'dart:math' as math;

import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';

/// Pure deterministic engine evaluating allergens, diet plan alignment,
/// smart meal swap eligibility, and rest-of-day macro compensation.
class DietPlanMatcherService {
  DietPlanMatcherService._();

  static final RegExp _splitRegex = RegExp(r'[,،/+;\n]+');
  static final RegExp _nonWordRegex = RegExp(r'[^\w\u0600-\u06FF\s]');
  static const Set<String> _ignoredAllergyTokens = {
    'لا',
    'لا يوجد',
    'لايوجد',
    'مافيش',
    'مفيش',
    'none',
    'no',
    'nothing',
    'nil',
    'n/a',
  };

  /// Detects allergies declared by the trainee against the meal title and
  /// identified ingredients, merging with any AI-reported [scan.allergyWarnings].
  static List<String> detectAllergens({
    required FoodScanResult scan,
    required String? rawAllergies,
  }) {
    final warnings = <String>{...scan.allergyWarnings};
    final raw = rawAllergies?.trim();
    if (raw == null || raw.isEmpty) {
      return warnings.toList();
    }

    final haystacks = <String>[
      _normalizeText(scan.mealNameAr),
      _normalizeText(scan.mealNameEn),
      _normalizeText(scan.cookingMethodAr),
      for (final item in scan.items) ...[
        _normalizeText(item.nameAr),
        _normalizeText(item.nameEn),
      ],
    ].where((s) => s.isNotEmpty).toList();

    for (final token in raw.split(_splitRegex)) {
      final cleanToken = token.trim();
      final normToken = _normalizeText(cleanToken);
      if (normToken.length < 2 || _ignoredAllergyTokens.contains(normToken)) {
        continue;
      }

      final tokenWords = normToken
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 2 && !_ignoredAllergyTokens.contains(w))
          .toList();

      for (final hay in haystacks) {
        if (hay.contains(normToken) ||
            tokenWords.any((w) => _containsWordOrStem(hay, w))) {
          warnings.add(
            safeTr(
              'foodScanner.allergyWarningTemplate',
              args: [cleanToken],
              fallback: 'تحذير حساسية: قد تحتوي الوجبة على ($cleanToken)',
            ),
          );
          break;
        }
      }
    }

    return warnings.toList();
  }

  /// Evaluates how well [scan] fits into [context]'s diet plan and daily budget.
  static PlanMatchEvaluation evaluate({
    required FoodScanResult scan,
    required TraineeDietContext context,
  }) {
    final allergens = detectAllergens(scan: scan, rawAllergies: context.allergies);
    final remCal = context.targetCalories > 0
        ? context.targetCalories - (context.consumedCaloriesToday + scan.totalCalories)
        : 0.0;
    final remP = context.targetProteinG > 0
        ? context.targetProteinG - (context.consumedProteinToday + scan.proteinG)
        : 0.0;
    final remC = context.targetCarbsG > 0
        ? context.targetCarbsG - (context.consumedCarbsToday + scan.carbsG)
        : 0.0;
    final remF = context.targetFatsG > 0
        ? context.targetFatsG - (context.consumedFatsToday + scan.fatsG)
        : 0.0;

    if (!context.hasActivePlan || context.meals.isEmpty) {
      final hasTargetOnly = context.targetCalories > 0;
      return PlanMatchEvaluation(
        status: PlanMatchStatus.noPlan,
        matchScorePct: 0,
        headlineAr: safeTr(
          'foodScanner.noActivePlanTitle',
          fallback: 'لا توجد خطة وجبات يومية مجدولة حالياً',
        ),
        explanationAr: hasTargetOnly
            ? safeTr(
                'foodScanner.noActivePlanWithCalories',
                args: [context.targetCalories.toStringAsFixed(0)],
                fallback:
                    'يمكنك متابعة تأثير هذه الوجبة على هدف السعرات اليومي (${context.targetCalories.toStringAsFixed(0)} سعرة).',
              )
            : safeTr(
                'foodScanner.noActivePlanGeneral',
                fallback:
                    'سيتم الاكتفاء بالتقييم الصحي العام حتى يضيف الكابتن خطتك الغذائية.',
              ),
        remainingCaloriesAfterMeal: remCal,
        remainingProteinAfterMeal: remP,
        remainingCarbsAfterMeal: remC,
        remainingFatsAfterMeal: remF,
        compensationAdviceAr: _buildDailyTargetNote(remCal, remP, remC, remF, hasTargetOnly),
        detectedAllergens: allergens,
      );
    }

    final unconsumed = context.meals.where((m) => !m.isConsumed).toList();
    final candidates = unconsumed.isNotEmpty ? unconsumed : context.meals;

    PlanMealSlot? bestSlot;
    int bestCombined = -1;
    int bestMacroScore = 0;
    int bestOverlapScore = 0;

    for (final slot in candidates) {
      final macroScore = _computeMacroScore(scan, slot);
      final overlapScore = _computeIngredientOverlap(scan, slot);
      final combined = (macroScore * 0.75 + overlapScore * 0.25).round().clamp(0, 100);
      if (combined > bestCombined) {
        bestCombined = combined;
        bestSlot = slot;
        bestMacroScore = macroScore;
        bestOverlapScore = overlapScore;
      }
    }

    final slot = bestSlot!;
    final calDelta = scan.totalCalories - slot.calories;
    final pDelta = scan.proteinG - slot.proteinG;
    final cDelta = scan.carbsG - slot.carbsG;
    final fDelta = scan.fatsG - slot.fatsG;

    final calDiffPct = slot.calories > 0 ? calDelta.abs() / slot.calories : 1.0;
    final proteinDiffPct = slot.proteinG > 0 ? pDelta.abs() / slot.proteinG : 0.0;

    final bool matchesHighProtein =
        slot.proteinG <= 10 || scan.proteinG >= slot.proteinG * 0.60;

    final bool isDirectInPlan = allergens.isEmpty &&
        ((bestCombined >= 75 &&
                bestOverlapScore >= 30 &&
                calDiffPct <= 0.22 &&
                proteinDiffPct <= 0.30) ||
            (bestOverlapScore >= 55 && calDiffPct <= 0.25));

    final bool isSmartSwap = !isDirectInPlan &&
        allergens.isEmpty &&
        bestMacroScore >= 60 &&
        (calDiffPct <= 0.30 || calDelta.abs() <= 220) &&
        matchesHighProtein;

    final PlanMatchStatus status;
    final String headlineAr;
    final String explanationAr;

    if (isDirectInPlan) {
      status = PlanMatchStatus.inPlan;
      headlineAr = safeTr(
        'foodScanner.inPlanTitle',
        args: [slot.labelAr],
        fallback: 'الوجبة ضمن خطتك الغذائية (${slot.labelAr})',
      );
      explanationAr = safeTr(
        'foodScanner.inPlanDesc',
        args: [bestCombined.toString(), slot.labelAr],
        fallback:
            'مكونات وقيم الطبق تتطابق بنسبة $bestCombined% مع وجبة «${slot.labelAr}» المقررة لك.',
      );
    } else if (isSmartSwap) {
      status = PlanMatchStatus.smartSwap;
      headlineAr = safeTr(
        'foodScanner.smartSwapTitle',
        args: [slot.labelAr],
        fallback: 'تصلح كبديل ذكي لوجبة «${slot.labelAr}»',
      );
      explanationAr = safeTr(
        'foodScanner.smartSwapDesc',
        args: [slot.labelAr, bestCombined.toString()],
        fallback:
            'لا تطابق مكونات ${slot.labelAr} حرفياً، لكنها قريبة بنسبة $bestCombined% في السعرات والبروتين ويمكن اعتمادها كبديل.',
      );
    } else {
      status = PlanMatchStatus.outOfPlan;
      headlineAr = safeTr(
        'foodScanner.outOfPlanTitle',
        fallback: 'هذه الوجبة خارج خطتك الغذائية الحالية',
      );
      if (allergens.isNotEmpty) {
        explanationAr = safeTr(
          'foodScanner.outOfPlanAllergyDesc',
          fallback:
              'تحذير حساسية نشط — يُنصح بتجنب الوجبة وعدم اعتمادها كبديل في خطتك.',
        );
      } else if (!matchesHighProtein && slot.proteinG > 10) {
        explanationAr = safeTr(
          'foodScanner.outOfPlanLowProteinDesc',
          args: [
            scan.proteinG.toStringAsFixed(0),
            slot.labelAr,
            slot.proteinG.toStringAsFixed(0),
          ],
          fallback:
              'البروتين في هذه الوجبة (${scan.proteinG.toStringAsFixed(0)} جم) أقل بكثير من احتياج وجبة «${slot.labelAr}» (${slot.proteinG.toStringAsFixed(0)} جم).',
        );
      } else {
        explanationAr = safeTr(
          'foodScanner.outOfPlanDiffDesc',
          args: [slot.labelAr],
          fallback:
              'تختلف السعرات أو الماكروز بفارق واضح عن أقرب وجبة متبقية (${slot.labelAr}).',
        );
      }
    }

    final advice = _buildCompensationAdvice(
      status: status,
      slot: slot,
      calDelta: calDelta,
      pDelta: pDelta,
      cDelta: cDelta,
      fDelta: fDelta,
      remCal: remCal,
      hasTarget: context.targetCalories > 0,
    );

    return PlanMatchEvaluation(
      status: status,
      matchScorePct: bestCombined,
      headlineAr: headlineAr,
      explanationAr: explanationAr,
      bestMealSlot: slot,
      calorieDelta: _round1(calDelta),
      proteinDelta: _round1(pDelta),
      carbsDelta: _round1(cDelta),
      fatsDelta: _round1(fDelta),
      remainingCaloriesAfterMeal: _round1(remCal),
      remainingProteinAfterMeal: _round1(remP),
      remainingCarbsAfterMeal: _round1(remC),
      remainingFatsAfterMeal: _round1(remF),
      compensationAdviceAr: advice,
      detectedAllergens: allergens,
    );
  }

  static int _computeMacroScore(FoodScanResult scan, PlanMealSlot slot) {
    final calSim = _closeness(scan.totalCalories, slot.calories, minBase: 200);
    final pSim = _closeness(scan.proteinG, slot.proteinG, minBase: 12);
    final cSim = _closeness(scan.carbsG, slot.carbsG, minBase: 18);
    final fSim = _closeness(scan.fatsG, slot.fatsG, minBase: 8);

    final weighted = calSim * 0.45 + pSim * 0.30 + cSim * 0.15 + fSim * 0.10;
    return (weighted * 100).round().clamp(0, 100);
  }

  static double _closeness(double actual, double target, {double minBase = 10}) {
    if (actual <= 0 && target <= 0) return 1.0;
    final denom = math.max(math.max(actual, target), minBase);
    return (1.0 - (actual - target).abs() / denom).clamp(0.0, 1.0);
  }

  static int _computeIngredientOverlap(FoodScanResult scan, PlanMealSlot slot) {
    if (slot.ingredientNames.isEmpty) return 0;

    final scanTokens = <String>{
      ..._tokenize(scan.mealNameAr),
      ..._tokenize(scan.mealNameEn),
      for (final item in scan.items) ...[
        ..._tokenize(item.nameAr),
        ..._tokenize(item.nameEn),
      ],
    };
    if (scanTokens.isEmpty) return 0;

    int matchedIngredients = 0;
    for (final ing in slot.ingredientNames) {
      final ingTokens = _tokenize(ing);
      if (ingTokens.isEmpty) continue;
      final hit = ingTokens.any(
        (t) => scanTokens.any((s) => s == t || s.contains(t) || t.contains(s)),
      );
      if (hit) matchedIngredients++;
    }

    return ((matchedIngredients / slot.ingredientNames.length) * 100)
        .round()
        .clamp(0, 100);
  }

  static String _buildCompensationAdvice({
    required PlanMatchStatus status,
    required PlanMealSlot slot,
    required double calDelta,
    required double pDelta,
    required double cDelta,
    required double fDelta,
    required double remCal,
    required bool hasTarget,
  }) {
    if (status == PlanMatchStatus.inPlan && calDelta.abs() <= 80) {
      return safeTr(
        'foodScanner.compBalanced',
        args: [slot.labelAr],
        fallback:
            'ممتاز! الوجبة متزنة مع خطة «${slot.labelAr}» ولا تحتاج إلى تعديل باقي وجباتك اليوم.',
      );
    }

    final tips = <String>[];
    if (cDelta > 15) {
      final riceGrams = ((cDelta / 28) * 100).round();
      tips.add(
        safeTr(
          'foodScanner.compReduceCarbs',
          args: [cDelta.toStringAsFixed(0), riceGrams.toString()],
          fallback:
              'قلّل النشويات في الوجبة التالية بحوالي ${cDelta.toStringAsFixed(0)} جم كارب (ما يعادل ~$riceGrams جم أرز مطبوخ).',
        ),
      );
    }
    if (pDelta < -10) {
      final chickenGrams = (((-pDelta) / 31) * 100).round();
      tips.add(
        safeTr(
          'foodScanner.compAddProtein',
          args: [(-pDelta).toStringAsFixed(0), chickenGrams.toString()],
          fallback:
              'عوّض نقص البروتين (+${(-pDelta).toStringAsFixed(0)} جم) بإضافة ~$chickenGrams جم صدر دجاج أو بياض بيض أو سكوب واي.',
        ),
      );
    }
    if (fDelta > 8) {
      final oilSpoons = (fDelta / 14).toStringAsFixed(1);
      tips.add(
        safeTr(
          'foodScanner.compHighFat',
          args: [fDelta.toStringAsFixed(0), oilSpoons],
          fallback:
              'الدهون أعلى بـ ${fDelta.toStringAsFixed(0)} جم — استغني عن نحو $oilSpoons ملعقة زيت/مكسرات في وجبتك القادمة.',
        ),
      );
    }

    if (tips.isEmpty && calDelta.abs() > 80) {
      if (calDelta > 0) {
        tips.add(
          safeTr(
            'foodScanner.compHigherCal',
            args: [calDelta.toStringAsFixed(0), slot.labelAr],
            fallback:
                'تزيد هذه الوجبة بنحو ${calDelta.toStringAsFixed(0)} سعرة عن «${slot.labelAr}»؛ يُنصح بخفض نفس القدر من كارب/دهون آخر وجبة أو زيادة 20 دقيقة مشي.',
          ),
        );
      } else {
        tips.add(
          safeTr(
            'foodScanner.compLowerCal',
            args: [(-calDelta).toStringAsFixed(0), slot.labelAr],
            fallback:
                'تقل هذه الوجبة بنحو ${(-calDelta).toStringAsFixed(0)} سعرة عن «${slot.labelAr}»؛ يمكنك إضافة ثمرة فاكهة أو مصدر بروتين خفيف إذا شعرت بالجوع.',
          ),
        );
      }
    }

    if (hasTarget && remCal < 0) {
      tips.add(
        safeTr(
          'foodScanner.compOverDaily',
          args: [(-remCal).toStringAsFixed(0)],
          fallback:
              'تنبيه: بهذه الوجبة سيتجاوز إجمالي اليوم هدفك بـ ${(-remCal).toStringAsFixed(0)} سعرة.',
        ),
      );
    }

    return tips.join(' ');
  }

  static String _buildDailyTargetNote(
    double remCal,
    double remP,
    double remC,
    double remF,
    bool hasTarget,
  ) {
    if (!hasTarget) return '';
    if (remCal >= 0) {
      return safeTr(
        'foodScanner.remBudgetLine',
        args: [
          remCal.toStringAsFixed(0),
          remP.toStringAsFixed(0),
          remC.toStringAsFixed(0),
          remF.toStringAsFixed(0),
        ],
        fallback:
            'سيتبقى لك اليوم ${remCal.toStringAsFixed(0)} سعرة (P ${remP.toStringAsFixed(0)}g • C ${remC.toStringAsFixed(0)}g • F ${remF.toStringAsFixed(0)}g).',
      );
    }
    return safeTr(
      'foodScanner.overBudgetLine',
      args: [(-remCal).toStringAsFixed(0)],
      fallback:
          'تتجاوز بهذه الوجبة هدف السعرات اليومي بمقدار ${(-remCal).toStringAsFixed(0)} سعرة.',
    );
  }

  static String _normalizeText(String input) {
    var out = input.toLowerCase().trim();
    out = out
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[\u064B-\u065F]'), '')
        .replaceAll(_nonWordRegex, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return out;
  }

  static Set<String> _tokenize(String input) {
    final norm = _normalizeText(input);
    if (norm.isEmpty) return const {};
    return norm
        .split(' ')
        .map((w) => (w.startsWith('ال') && w.length >= 4) ? w.substring(2) : w)
        .where((w) => w.length >= 2)
        .toSet();
  }

  static bool _containsWordOrStem(String haystack, String word) {
    if (haystack.contains(word)) return true;
    if (word.startsWith('ال') && word.length >= 4) {
      return haystack.contains(word.substring(2));
    }
    return false;
  }

  static double _round1(double v) => (v * 10).roundToDouble() / 10;
}
