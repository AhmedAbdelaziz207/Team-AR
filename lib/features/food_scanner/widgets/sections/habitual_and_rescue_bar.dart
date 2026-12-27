import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/macro_rescue_service.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Zero-Cost Habitual Meals 1-tap cloning bar + Pre-Meal Macro Rescue button.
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
          icon: const Icon(Icons.restaurant_rounded, size: 18),
          label: Text(
            'باقي لي إيه آكله النهاردة؟ (اقتراح فوري مجاني)',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF0F766E),
            backgroundColor: const Color(0xFFF0FDFA),
            side: const BorderSide(color: Color(0xFF99F6E4)),
            minimumSize: Size(double.infinity, 42.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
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
                  padding: EdgeInsetsDirectional.only(end: 6.w),
                  child: ActionChip(
                    avatar: const Icon(
                      Icons.bolt_rounded,
                      size: 16,
                      color: Color(0xFFD97706),
                    ),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: FoodScannerTokens.borderSubtle),
                    label: Text(
                      '${item.template.mealNameAr} (${item.template.totalCalories.round()} سعرة)',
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
