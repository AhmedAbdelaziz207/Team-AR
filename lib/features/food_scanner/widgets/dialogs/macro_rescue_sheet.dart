import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/services/macro_rescue_service.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Modal bottom sheet showing 3 deterministic Egyptian meal options that close
/// the trainee's remaining calories & protein without exceeding their plan.
Future<MacroRescueOption?> showMacroRescueSheet({
  required BuildContext context,
  required DailyScannedNutritionSummary todayTotals,
  required TraineeDietContext? dietContext,
}) {
  return showModalBottomSheet<MacroRescueOption>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _MacroRescueSheet(
      todayTotals: todayTotals,
      dietContext: dietContext,
    ),
  );
}

class _MacroRescueSheet extends StatelessWidget {
  final DailyScannedNutritionSummary todayTotals;
  final TraineeDietContext? dietContext;

  const _MacroRescueSheet({
    required this.todayTotals,
    required this.dietContext,
  });

  @override
  Widget build(BuildContext context) {
    final options = MacroRescueService.buildRescueOptions(
      todayTotals: todayTotals,
      dietContext: dietContext,
    );
    final remCal = (dietContext != null && dietContext!.targetCalories > 0)
        ? dietContext!.remainingCaloriesBeforeScan.round()
        : (2100 - todayTotals.calories).clamp(0, 2100).round();
    final remProt = (dietContext != null && dietContext!.targetProteinG > 0)
        ? dietContext!.remainingProteinBeforeScan.round()
        : (150 - todayTotals.proteinG).clamp(0, 150).round();

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              'آكل إيه دلوقتي بالمتبقي؟ 🎯',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15.5.sp,
                fontWeight: FontWeight.bold,
                color: FoodScannerTokens.inkPrimary,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              'المتبقي لليوم تقريباً: $remCal سعرة • $remProt جم بروتين (تسجيل فوري مجاني بدون استهلاك صور)',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                color: FoodScannerTokens.inkMuted,
              ),
            ),
            SizedBox(height: 12.h),
            ...options.map(
              (opt) => Container(
                margin: EdgeInsets.only(bottom: 10.h),
                padding: EdgeInsets.all(12.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: FoodScannerTokens.borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt.titleAr,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              color: FoodScannerTokens.inkPrimary,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            opt.subtitleAr,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5.sp,
                              color: FoodScannerTokens.inkSecondary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '${NutritionFormat.kcal(opt.totalCalories)} • ${NutritionFormat.grams(opt.totalProteinG)} بروتين',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: FoodScannerTokens.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8.w),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: FoodScannerTokens.primary,
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 8.h,
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, opt),
                      child: Text(
                        'تسجيل',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
