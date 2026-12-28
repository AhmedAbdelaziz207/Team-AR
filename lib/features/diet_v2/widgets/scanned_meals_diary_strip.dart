import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Displays today's camera-logged meals on the Diary screen (`DietDashboardScreen`)
/// so daily totals & water stay consolidated in Diary while the camera stays focused.
class ScannedMealsDiaryStrip extends StatelessWidget {
  final List<FoodScanResult> meals;
  final VoidCallback onOpenCamera;

  const ScannedMealsDiaryStrip({
    super.key,
    required this.meals,
    required this.onOpenCamera,
  });

  @override
  Widget build(BuildContext context) {
    final totalCal = meals.fold<double>(0, (s, m) => s + m.totalCalories);
    final totalP = meals.fold<double>(0, (s, m) => s + m.proteinG);

    return ScannerCard(
      padding: EdgeInsets.all(14.w),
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
                      'وجبات مسجلة بالكاميرا اليوم (${meals.length})',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w800,
                        color: FoodScannerTokens.inkPrimary,
                      ),
                    ),
                    if (meals.isNotEmpty)
                      Text(
                        '${NutritionFormat.kcal(totalCal)} • بروتين ${NutritionFormat.grams(totalP)}',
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
              TextButton.icon(
                onPressed: onOpenCamera,
                style: TextButton.styleFrom(
                  foregroundColor: FoodScannerTokens.primary,
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                ),
                icon: Icon(Icons.camera_alt_outlined, size: 18.sp),
                label: Text(
                  'تصوير وجبة',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (meals.isNotEmpty) ...[
            SizedBox(height: 8.h),
            ...meals.take(5).map(
                  (m) => Padding(
                    padding: EdgeInsets.only(bottom: 6.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.mealNameAr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                              color: FoodScannerTokens.inkPrimary,
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          m.calorieRangeLabelAr,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: FoodScannerTokens.accentAlt,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
