import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/verdict_and_plan_cards.dart';

/// Displays allergy alerts, personalized health verdict, glycemic/processing
/// badges, pros/cons, and practical dish-improvement advice.
class HealthVerdictSection extends StatelessWidget {
  final FoodScanResult result;
  final List<String> detectedAllergens;
  final bool showAllergyBanner;

  const HealthVerdictSection({
    super.key,
    required this.result,
    this.detectedAllergens = const [],
    this.showAllergyBanner = true,
  });

  @override
  Widget build(BuildContext context) {
    final allAllergens = <String>{
      ...result.allergyWarnings,
      ...detectedAllergens,
    }.toList();

    final effectiveVerdict = allAllergens.isNotEmpty
        ? HealthVerdict.avoid
        : result.healthVerdict;

    final palette = _verdictPalette(effectiveVerdict, context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showAllergyBanner && allAllergens.isNotEmpty) ...[
          AllergyDangerBanner(allergens: allAllergens),
          SizedBox(height: 10.h),
        ],
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: palette.bg,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(palette.icon, color: palette.accent, size: 22.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      result.verdictTitleAr.isNotEmpty
                          ? result.verdictTitleAr
                          : palette.defaultTitle,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.bold,
                        color: palette.titleColor,
                      ),
                    ),
                  ),
                ],
              ),
              if (result.verdictSummaryAr.isNotEmpty) ...[
                SizedBox(height: 6.h),
                Text(
                  result.verdictSummaryAr,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.sp,
                    height: 1.45,
                    color: const Color(0xFF1E293B),
                  ),
                ),
              ],
              SizedBox(height: 10.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 6.h,
                children: [
                  if (result.cookingMethodAr.isNotEmpty)
                    QualityBadge(
                      label: safeTr(
                        'foodScanner.cookingMethodPrefix',
                        args: [result.cookingMethodAr],
                        fallback: 'طريقة الطهي: ${result.cookingMethodAr}',
                        context: context,
                      ),
                      color: const Color(0xFF102E50),
                    ),
                  QualityBadge(
                    label: safeTr(
                      'foodScanner.glycemicPrefix',
                      args: [_glycemicLabel(result.glycemicLoad, context)],
                      fallback:
                          'الأثر الجلايسيمي: ${_glycemicLabel(result.glycemicLoad, context)}',
                      context: context,
                    ),
                    color: _glycemicColor(result.glycemicLoad),
                  ),
                  QualityBadge(
                    label: _processingLabel(result.processingLevel, context),
                    color: _processingColor(result.processingLevel),
                  ),
                ],
              ),
              if (result.prosAr.isNotEmpty) ...[
                SizedBox(height: 10.h),
                VerdictBulletGroup(
                  title: safeTr('foodScanner.prosTitle', fallback: 'نقاط القوة', context: context),
                  items: result.prosAr,
                  icon: Icons.check_circle_outline_rounded,
                  color: const Color(0xFF047857),
                ),
              ],
              if (result.consAr.isNotEmpty) ...[
                SizedBox(height: 8.h),
                VerdictBulletGroup(
                  title: safeTr('foodScanner.consTitle', fallback: 'انتبه لهذه النقاط', context: context),
                  items: result.consAr,
                  icon: Icons.warning_amber_rounded,
                  color: const Color(0xFFB45309),
                ),
              ],
              if (result.howToImproveAr.isNotEmpty) ...[
                SizedBox(height: 10.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.auto_fix_high_rounded,
                        size: 16.sp,
                        color: const Color(0xFF0F766E),
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              safeTr(
                                'foodScanner.improveTitle',
                                fallback: 'كيف تحسّن هذا الطبق الآن؟',
                                context: context,
                              ),
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0F766E),
                              ),
                            ),
                            Text(
                              result.howToImproveAr,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 11.5.sp,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  static _VerdictPalette _verdictPalette(HealthVerdict v, BuildContext ctx) =>
      switch (v) {
        HealthVerdict.ideal => _VerdictPalette(
            bg: const Color(0xFFEDF7F4),
            border: const Color(0xFFB7E0D5),
            accent: const Color(0xFF0D7A5F),
            titleColor: const Color(0xFF111827),
            icon: Icons.verified_outlined,
            defaultTitle: safeTr(
              'foodScanner.verdictIdealDefault',
              fallback: 'اختيار صحي ممتاز لهدفك',
              context: ctx,
            ),
          ),
        HealthVerdict.moderate => _VerdictPalette(
            bg: const Color(0xFFFEF6EC),
            border: const Color(0xFFF6D4A6),
            accent: const Color(0xFFB45309),
            titleColor: const Color(0xFF111827),
            icon: Icons.thumb_up_alt_outlined,
            defaultTitle: safeTr(
              'foodScanner.verdictModerateDefault',
              fallback: 'مناسبة مع مراعاة حجم الحصة',
              context: ctx,
            ),
          ),
        HealthVerdict.caution => _VerdictPalette(
            bg: const Color(0xFFFEF6EC),
            border: const Color(0xFFF6D4A6),
            accent: const Color(0xFFB45309),
            titleColor: const Color(0xFF111827),
            icon: Icons.warning_amber_rounded,
            defaultTitle: safeTr(
              'foodScanner.verdictCautionDefault',
              fallback: 'انتبه للسعرات أو الدهون المرتفعة',
              context: ctx,
            ),
          ),
        HealthVerdict.avoid => _VerdictPalette(
            bg: const Color(0xFFFEF2F2),
            border: const Color(0xFFFECACA),
            accent: const Color(0xFFDC2626),
            titleColor: const Color(0xFF991B1B),
            icon: Icons.dangerous_outlined,
            defaultTitle: safeTr(
              'foodScanner.verdictAvoidDefault',
              fallback: 'غير مناسبة لخطتك أو بها تحذير حساسية',
              context: ctx,
            ),
          ),
      };

  static String _glycemicLabel(GlycemicLoadLevel g, BuildContext ctx) =>
      switch (g) {
        GlycemicLoadLevel.low =>
          safeTr('foodScanner.glycemicLow', fallback: 'منخفض', context: ctx),
        GlycemicLoadLevel.medium =>
          safeTr('foodScanner.glycemicMedium', fallback: 'متوسط', context: ctx),
        GlycemicLoadLevel.high =>
          safeTr('foodScanner.glycemicHigh', fallback: 'مرتفع', context: ctx),
      };

  static Color _glycemicColor(GlycemicLoadLevel g) => switch (g) {
        GlycemicLoadLevel.low => const Color(0xFF0D7A5F),
        GlycemicLoadLevel.medium => const Color(0xFFB45309),
        GlycemicLoadLevel.high => const Color(0xFFB45309),
      };

  static String _processingLabel(ProcessingLevel p, BuildContext ctx) =>
      switch (p) {
        ProcessingLevel.whole => safeTr(
            'foodScanner.procWhole',
            fallback: 'غذاء طبيعي كامل',
            context: ctx,
          ),
        ProcessingLevel.minimallyProcessed => safeTr(
            'foodScanner.procMinimal',
            fallback: 'تحضير منزلي / بسيط',
            context: ctx,
          ),
        ProcessingLevel.ultraProcessed => safeTr(
            'foodScanner.procUltra',
            fallback: 'فائق المعالجة',
            context: ctx,
          ),
      };

  static Color _processingColor(ProcessingLevel p) => switch (p) {
        ProcessingLevel.whole => const Color(0xFF0D7A5F),
        ProcessingLevel.minimallyProcessed => const Color(0xFF4B5563),
        ProcessingLevel.ultraProcessed => const Color(0xFFB45309),
      };
}

class _VerdictPalette {
  final Color bg;
  final Color border;
  final Color accent;
  final Color titleColor;
  final IconData icon;
  final String defaultTitle;

  const _VerdictPalette({
    required this.bg,
    required this.border,
    required this.accent,
    required this.titleColor,
    required this.icon,
    required this.defaultTitle,
  });
}
