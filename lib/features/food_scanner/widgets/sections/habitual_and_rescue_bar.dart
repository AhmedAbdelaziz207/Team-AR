import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/macro_rescue_service.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Zero-AI Habitual Meals 1-tap cloning bar + Pre-Meal Macro Rescue button.
class HabitualAndRescueBar extends StatelessWidget {
  final List<FoodScanResult> history;
  final bool isDisabled;
  final VoidCallback onMacroRescueTap;
  final ValueChanged<FoodScanResult> onRepeatHabitualTap;

  const HabitualAndRescueBar({
    super.key,
    required this.history,
    required this.isDisabled,
    required this.onMacroRescueTap,
    required this.onRepeatHabitualTap,
  });

  @override
  Widget build(BuildContext context) {
    final habitual = MacroRescueService.extractTopHabitualMeals(history);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: isDisabled ? null : onMacroRescueTap,
          icon: Icon(Icons.restaurant_rounded, size: 18.sp),
          label: Text(
            'باقي لي إيه آكله النهاردة؟',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: FoodScannerTokens.primary,
            backgroundColor: FoodScannerTokens.primarySoft,
            side: const BorderSide(color: FoodScannerTokens.primaryBorder),
            minimumSize: Size(double.infinity, 44.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                FoodScannerTokens.controlRadius,
              ),
            ),
          ),
        ),
        if (habitual.isNotEmpty) ...[
          SizedBox(height: 8.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: habitual.map((item) {
                return Padding(
                  padding: EdgeInsetsDirectional.only(end: 8.w),
                  child: ActionChip(
                    avatar: const Icon(
                      Icons.replay_rounded,
                      size: 16,
                      color: FoodScannerTokens.accentAlt,
                    ),
                    backgroundColor: FoodScannerTokens.surface,
                    side: const BorderSide(color: FoodScannerTokens.borderSubtle),
                    label: Text(
                      '${item.template.mealNameAr} (${NutritionFormat.kcal(item.template.totalCalories)})',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: FoodScannerTokens.inkPrimary,
                      ),
                    ),
                    onPressed: isDisabled
                        ? null
                        : () => onRepeatHabitualTap(item.template),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }
}
