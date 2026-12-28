import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Sticky bottom action bar pinned while viewing a scanned meal result.
/// Keeps the primary "Add to Diary" CTA always reachable with double-click
/// protection and unified calorie range formatting.
class StickyAddMealBar extends StatelessWidget {
  final FoodScanResult result;
  final bool isSaved;
  final bool hasUnsavedChanges;
  final bool isSaving;
  final VoidCallback onPressed;

  const StickyAddMealBar({
    super.key,
    required this.result,
    required this.isSaved,
    required this.hasUnsavedChanges,
    required this.isSaving,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final calLabel = result.isPureWater
        ? NutritionFormat.volumeMl(result.effectiveHydrationMl)
        : (result.hasCalorieRange
            ? result.calorieRangeLabelAr
            : NutritionFormat.kcal(result.totalCalories));

    final String ctaText;
    final IconData icon;
    if (isSaved && !hasUnsavedChanges) {
      ctaText = 'تمت الإضافة لليوميات ✓';
      icon = Icons.check_circle_rounded;
    } else if (isSaved && hasUnsavedChanges) {
      ctaText = 'حفظ التعديلات • $calLabel';
      icon = Icons.save_rounded;
    } else {
      ctaText = 'إضافة لليوميات • $calLabel';
      icon = Icons.add_task_rounded;
    }

    final disabled = isSaving || (isSaved && !hasUnsavedChanges);

    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 12.h),
      decoration: const BoxDecoration(
        color: FoodScannerTokens.surface,
        border: Border(
          top: BorderSide(color: FoodScannerTokens.borderSubtle),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 50.h,
          child: ElevatedButton.icon(
            onPressed: disabled ? null : onPressed,
            icon: isSaving
                ? SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : Icon(icon, size: 20.sp),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                ctaText,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: FoodScannerTokens.primary,
              disabledBackgroundColor: isSaved && !hasUnsavedChanges
                  ? FoodScannerTokens.primarySoft
                  : FoodScannerTokens.surfaceSubtle,
              disabledForegroundColor: isSaved && !hasUnsavedChanges
                  ? FoodScannerTokens.primary
                  : FoodScannerTokens.inkMuted,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  FoodScannerTokens.controlRadius,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
