import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

class ScannedMealHistoryCard extends StatelessWidget {
  final FoodScanResult item;
  final VoidCallback onTap;
  final VoidCallback? onRepeat;
  final VoidCallback onDelete;

  const ScannedMealHistoryCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onRepeat,
    required this.onDelete,
  });

  String _formatDateTime(BuildContext context) {
    final dt = item.scannedAt.toLocal();
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final period = dt.hour >= 12
        ? safeTr('common.pm', fallback: 'م', context: context)
        : safeTr('common.am', fallback: 'ص', context: context);
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} • $hour:$min $period';
  }

  Color _accentColor() {
    if (item.isWaterOrDrink) return FoodScannerTokens.water;
    return switch (item.healthVerdict) {
      HealthVerdict.ideal => FoodScannerTokens.success,
      HealthVerdict.moderate => FoodScannerTokens.warning,
      HealthVerdict.caution => const Color(0xFFEA580C),
      HealthVerdict.avoid => FoodScannerTokens.danger,
    };
  }

  (String, Color)? _badge(BuildContext context) {
    if (item.isWaterOrDrink && item.effectiveHydrationMl > 0) {
      return ('💧 ${item.effectiveHydrationMl.round()} مل', FoodScannerTokens.water);
    }
    if (item.adoptedAsMealId != null) {
      return (
        safeTr('foodScanner.badgeAdopted', fallback: 'معتمدة ✅', context: context),
        FoodScannerTokens.success,
      );
    }
    if (item.sourceType == ScanSourceType.barcode) {
      return ('باركود 100%', FoodScannerTokens.success);
    }
    return switch (item.planMatchStatus) {
      PlanMatchStatus.inPlan => (
          safeTr('foodScanner.badgeInPlan', fallback: 'ضمن الخطة', context: context),
          FoodScannerTokens.success,
        ),
      PlanMatchStatus.smartSwap => (
          safeTr('foodScanner.badgeSmartSwap', fallback: 'بديل ذكي', context: context),
          FoodScannerTokens.protein,
        ),
      PlanMatchStatus.outOfPlan => (
          safeTr('foodScanner.badgeOutOfPlan', fallback: 'خارج الخطة', context: context),
          FoodScannerTokens.danger,
        ),
      PlanMatchStatus.noPlan => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isAr = isArabicLocale(context);
    final displayName = (!isAr && item.mealNameEn.isNotEmpty)
        ? item.mealNameEn
        : item.mealNameAr;
    final kcalUnit = safeTr('common.kcalShort', fallback: 'سعرة', context: context);
    final accent = _accentColor();
    final badge = _badge(context);

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surface,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: FoodScannerTokens.borderSubtle),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20.r,
                backgroundColor: accent.withValues(alpha: 0.14),
                child: Icon(
                  item.isWaterOrDrink
                      ? Icons.water_drop_rounded
                      : item.sourceType == ScanSourceType.barcode ||
                              item.scanMode == ScanMode.label
                          ? Icons.qr_code_2_rounded
                          : Icons.restaurant_menu_rounded,
                  color: accent,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              color: FoodScannerTokens.inkPrimary,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          SizedBox(width: 6.w),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 7.w,
                              vertical: 2.h,
                            ),
                            decoration: BoxDecoration(
                              color: badge.$2.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Text(
                              badge.$1,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 9.5.sp,
                                fontWeight: FontWeight.bold,
                                color: badge.$2,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      item.isPureWater
                          ? '${_formatDateTime(context)} • 0 $kcalUnit'
                          : '${_formatDateTime(context)} • ${item.totalCalories.toStringAsFixed(0)} $kcalUnit • P ${item.proteinG.toStringAsFixed(0)}g • C ${item.carbsG.toStringAsFixed(0)}g • F ${item.fatsG.toStringAsFixed(0)}g',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 10.5.sp,
                        color: FoodScannerTokens.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRepeat != null)
                IconButton(
                  tooltip: safeTr(
                    'foodScanner.repeatTodayTooltip',
                    fallback: 'تكرار اليوم مجاناً',
                    context: context,
                  ),
                  icon: Icon(
                    Icons.replay_circle_filled_rounded,
                    color: FoodScannerTokens.navyDark,
                    size: 22.sp,
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onRepeat!();
                  },
                ),
              IconButton(
                tooltip: safeTr(
                  'foodScanner.deleteFromHistory',
                  fallback: 'حذف من السجل',
                  context: context,
                ),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: FoodScannerTokens.danger,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
