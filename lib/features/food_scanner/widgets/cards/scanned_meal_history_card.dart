import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Unified light-theme history row using `ScannerCard` + `NutritionFormat` units.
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
    final period = dt.hour >= 12 ? 'م' : 'ص';
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month} • $hour:$min $period';
  }

  (String, Color)? _badge() {
    if (item.isWaterOrDrink && item.effectiveHydrationMl > 0) {
      return (NutritionFormat.volumeMl(item.effectiveHydrationMl), FoodScannerTokens.primary);
    }
    if (item.adoptedAsMealId != null) {
      return ('معتمدة', FoodScannerTokens.primary);
    }
    if (item.sourceType == ScanSourceType.barcode) {
      return ('باركود', FoodScannerTokens.primary);
    }
    return switch (item.planMatchStatus) {
      PlanMatchStatus.inPlan => ('ضمن الخطة', FoodScannerTokens.primary),
      PlanMatchStatus.smartSwap => ('بديل ذكي', FoodScannerTokens.primary),
      PlanMatchStatus.outOfPlan => ('خارج الخطة', FoodScannerTokens.accentAlt),
      PlanMatchStatus.noPlan => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isAr = isArabicLocale(context);
    final displayName = (!isAr && item.mealNameEn.isNotEmpty)
        ? item.mealNameEn
        : item.mealNameAr;
    final badge = _badge();

    return ScannerCard(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      child: InkWell(
        borderRadius: BorderRadius.circular(FoodScannerTokens.controlRadius),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6.w,
                    runSpacing: 4.h,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: FoodScannerTokens.inkPrimary,
                        ),
                      ),
                      if (badge != null)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 7.w,
                            vertical: 2.h,
                          ),
                          decoration: BoxDecoration(
                            color: badge.$2 == FoodScannerTokens.primary
                                ? FoodScannerTokens.primarySoft
                                : FoodScannerTokens.accentAltSoft,
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Text(
                            badge.$1,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w700,
                              color: badge.$2,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    item.isPureWater
                        ? '${_formatDateTime(context)} • 0 ${NutritionFormat.kcalUnitAr}'
                        : '${_formatDateTime(context)} • ${item.calorieRangeLabelAr} • ب ${NutritionFormat.grams(item.proteinG)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.sp,
                      color: FoodScannerTokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (onRepeat != null)
              IconButton(
                tooltip: 'تكرار اليوم',
                icon: Icon(
                  Icons.replay_rounded,
                  color: FoodScannerTokens.primary,
                  size: 20.sp,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onRepeat!();
                },
              ),
            IconButton(
              tooltip: 'حذف',
              icon: Icon(
                Icons.delete_outline_rounded,
                color: FoodScannerTokens.danger,
                size: 20.sp,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
