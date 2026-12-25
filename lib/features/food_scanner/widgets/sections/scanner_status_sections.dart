import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Compact 2-second Live Daily HUD highlighting what the trainee truly needs:
/// Remaining Calories + Remaining Protein (g) + Live Hydration bar with +250/+600ml
/// quick buttons + Transparent Fair Daily AI Quota pill.
class TodayBudgetBanner extends StatelessWidget {
  final DailyScannedNutritionSummary totals;
  final TraineeDietContext? dietContext;
  final AiScanQuotaInfo quota;
  final ValueChanged<double>? onQuickWaterTap;

  const TodayBudgetBanner({
    super.key,
    required this.totals,
    required this.dietContext,
    this.quota = const AiScanQuotaInfo(),
    this.onQuickWaterTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasTarget = (dietContext?.targetCalories ?? 0) > 0;
    final targetCal = dietContext?.targetCalories ?? 0;
    final consumedCal = dietContext?.consumedCaloriesToday ?? totals.calories;
    final remCal = hasTarget ? (targetCal - consumedCal) : 0.0;
    final calRatio = hasTarget ? (consumedCal / targetCal).clamp(0.0, 1.0) : 0.0;

    final targetP = dietContext?.targetProteinG ?? 0;
    final consumedP = dietContext?.consumedProteinToday ?? totals.proteinG;
    final remP = targetP > 0 ? (targetP - consumedP).clamp(0.0, 999.0) : 0.0;

    final waterMl = dietContext?.consumedWaterMlToday ?? totals.waterMl;
    final waterTargetL = dietContext?.waterTargetLiters ?? 3.0;
    final waterTargetMl = waterTargetL * 1000.0;
    final waterRatio =
        waterTargetMl > 0 ? (waterMl / waterTargetMl).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: FoodScannerTokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasTarget
                          ? (remCal >= 0
                              ? 'متبقي اليوم: ${remCal.round()} سعرة'
                              : 'تجاوز اليوم: +${(-remCal).round()} سعرة')
                          : 'إجمالي اليوم: ${consumedCal.round()} سعرة',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w800,
                        color: hasTarget && remCal < 0
                            ? FoodScannerTokens.danger
                            : FoodScannerTokens.inkPrimary,
                      ),
                    ),
                    Text(
                      targetP > 0
                          ? 'بروتين متبقي ${remP.round()}g • مستهلك ${consumedCal.round()}/${targetCal.round()}'
                          : 'P ${totals.proteinG.round()}g • C ${totals.carbsG.round()}g • F ${totals.fatsG.round()}g (${totals.mealsCount} وجبات)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: FoodScannerTokens.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              _QuotaPill(quota: quota),
            ],
          ),
          if (hasTarget) ...[
            SizedBox(height: 8.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(6.r),
              child: LinearProgressIndicator(
                value: calRatio,
                minHeight: 6.h,
                backgroundColor: FoodScannerTokens.surfaceSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(
                  remCal < 0
                      ? FoodScannerTokens.danger
                      : FoodScannerTokens.primary,
                ),
              ),
            ),
          ],
          SizedBox(height: 10.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: FoodScannerTokens.waterBg,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: FoodScannerTokens.water.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.water_drop_rounded,
                  color: FoodScannerTokens.water,
                  size: 18.sp,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '💧 ${(waterMl / 1000).toStringAsFixed(2)} / ${waterTargetL.toStringAsFixed(1)} لتر',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.bold,
                          color: FoodScannerTokens.navyDark,
                        ),
                      ),
                      SizedBox(height: 3.h),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4.r),
                        child: LinearProgressIndicator(
                          value: waterRatio,
                          minHeight: 5.h,
                          backgroundColor: Colors.white,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            FoodScannerTokens.water,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onQuickWaterTap != null) ...[
                  SizedBox(width: 6.w),
                  _QuickWaterChip(
                    label: '+250',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onQuickWaterTap!(250);
                    },
                  ),
                  SizedBox(width: 4.w),
                  _QuickWaterChip(
                    label: '+600',
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onQuickWaterTap!(600);
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuotaPill extends StatelessWidget {
  final AiScanQuotaInfo quota;

  const _QuotaPill({required this.quota});

  @override
  Widget build(BuildContext context) {
    if (!quota.enforced) {
      return const SizedBox.shrink();
    }
    final isEmpty = quota.remaining <= 0;
    final isLow = quota.remaining <= 3;
    final color = isEmpty
        ? FoodScannerTokens.danger
        : isLow
            ? FoodScannerTokens.warning
            : FoodScannerTokens.navyDark;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Text(
        '📸 ${quota.remaining}/${quota.limit}',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 10.5.sp,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _QuickWaterChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickWaterChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: FoodScannerTokens.water,
      borderRadius: BorderRadius.circular(8.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8.r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// Stepped live analysis progress card replacing a lone spinner.
class AnalyzingShimmerCard extends StatelessWidget {
  final File? imageFile;
  final String? statusLabel;

  const AnalyzingShimmerCard({
    super.key,
    this.imageFile,
    this.statusLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: FoodScannerTokens.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          if (imageFile != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14.r),
              child: Image.file(
                imageFile!,
                height: 150.h,
                width: double.infinity,
                fit: BoxFit.cover,
                cacheWidth: 600,
              ),
            ),
            SizedBox(height: 12.h),
          ],
          LinearProgressIndicator(
            minHeight: 5.h,
            borderRadius: BorderRadius.circular(6.r),
            backgroundColor: FoodScannerTokens.surfaceSubtle,
            color: FoodScannerTokens.primary,
          ),
          SizedBox(height: 12.h),
          Text(
            statusLabel ??
                safeTr(
                  'foodScanner.analyzingBanner',
                  fallback:
                      'جاري تحليل المكونات وتدقيق القيم بقاعدة البيانات ومطابقة خطتك...',
                  context: context,
                ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.sp,
              fontWeight: FontWeight.bold,
              color: FoodScannerTokens.navyDark,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'فحص الجودة ✓  •  تمييز المكونات والحجم  •  تدقيق USDA  •  حساب المتبقي',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              color: FoodScannerTokens.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyInstructionCard extends StatelessWidget {
  final bool hasHistory;

  const EmptyInstructionCard({super.key, required this.hasHistory});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: FoodScannerTokens.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 34.sp,
            color: FoodScannerTokens.primary,
          ),
          SizedBox(height: 8.h),
          Text(
            safeTr(
              'foodScanner.emptyTitle',
              fallback: 'صوّر طبقك أو زجاجة المياه أو امسح الباركود الآن',
              context: context,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: FoodScannerTokens.inkPrimary,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            hasHistory
                ? 'استخدم الباركود أو البحث السريع أو تكرار وجباتك بالأسفل بدقة 100% ومجاناً بلا حدود.'
                : 'احصل خلال ثانيتين على السعرات، البروتين المتبقي، عدّاد المياه، ومدى توافق الوجبة مع خطة الكابتن.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5.sp,
              color: FoodScannerTokens.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class ScanErrorCard extends StatelessWidget {
  final String message;
  final bool isQuotaExceeded;
  final VoidCallback? onRetry;
  final VoidCallback? onBarcodeTap;
  final VoidCallback? onSearchDbTap;
  final VoidCallback? onQuickWaterTap;

  const ScanErrorCard({
    super.key,
    required this.message,
    this.isQuotaExceeded = false,
    this.onRetry,
    this.onBarcodeTap,
    this.onSearchDbTap,
    this.onQuickWaterTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isQuotaExceeded
        ? FoodScannerTokens.warningBg
        : FoodScannerTokens.dangerBg;
    final accent =
        isQuotaExceeded ? FoodScannerTokens.warning : FoodScannerTokens.danger;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5.sp,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            alignment: WrapAlignment.center,
            children: [
              if (!isQuotaExceeded && onRetry != null)
                ElevatedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    safeTr(
                      'foodScanner.retryAnalyzeBtn',
                      fallback: 'إعادة التحليل',
                      context: context,
                    ),
                    style: const TextStyle(fontFamily: 'Cairo'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                  ),
                ),
              if (onBarcodeTap != null)
                OutlinedButton.icon(
                  onPressed: onBarcodeTap,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text(
                    'مسح باركود (مجاني)',
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                  ),
                ),
              if (onSearchDbTap != null)
                OutlinedButton.icon(
                  onPressed: onSearchDbTap,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text(
                    'بحث سريع بالقاعدة',
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                  ),
                ),
              if (onQuickWaterTap != null)
                OutlinedButton.icon(
                  onPressed: onQuickWaterTap,
                  icon: const Icon(Icons.water_drop_rounded, size: 18),
                  label: const Text(
                    'مياه +500 مل',
                    style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
