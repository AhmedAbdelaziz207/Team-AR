import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/dialogs/edit_ingredient_grams_dialog.dart';

/// Tab 0 of NutritionResultSection: Portion selector, hidden-calorie chips,
/// editable gram-calibrated ingredient list, and missing-ingredient button.
class IngredientsCalibrationSection extends StatelessWidget {
  final FoodScanResult result;
  final List<double> portionOptions;
  final double portionMultiplier;
  final ValueChanged<double> onPortionChanged;
  final ValueChanged<String> onToggleQuickAdjustment;
  final void Function(int index, double grams) onEditIngredientGrams;
  final ValueChanged<int> onRemoveIngredient;
  final VoidCallback onAddMissingIngredient;

  const IngredientsCalibrationSection({
    super.key,
    required this.result,
    required this.portionOptions,
    required this.portionMultiplier,
    required this.onPortionChanged,
    required this.onToggleQuickAdjustment,
    required this.onEditIngredientGrams,
    required this.onRemoveIngredient,
    required this.onAddMissingIngredient,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              safeTr(
                'foodScanner.portionSizeLabel',
                fallback: 'حجم الحصة:',
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                fontWeight: FontWeight.bold,
                color: FoodScannerTokens.inkPrimary,
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Wrap(
                spacing: 6.w,
                children: portionOptions.map((factor) {
                  final isSelected = factor == portionMultiplier;
                  final label = factor == factor.roundToDouble()
                      ? '${factor.toInt()}x'
                      : '${factor}x';
                  return ChoiceChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11.sp,
                        color: isSelected
                            ? Colors.white
                            : FoodScannerTokens.inkPrimary,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: FoodScannerTokens.primary,
                    backgroundColor: FoodScannerTokens.surfaceSubtle,
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      onPortionChanged(factor);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        if (result.quickAdjustments.isNotEmpty) ...[
          SizedBox(height: 10.h),
          Container(
            padding: EdgeInsets.all(11.w),
            decoration: BoxDecoration(
              color: FoodScannerTokens.warningBg,
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: FoodScannerTokens.warning.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'معايرة فورية للسعرات المخفية:',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF92400E),
                  ),
                ),
                SizedBox(height: 6.h),
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: result.quickAdjustments
                      .map(
                        (adj) => FilterChip(
                          selected: adj.applied,
                          selectedColor:
                              FoodScannerTokens.primary.withValues(alpha: 0.16),
                          checkmarkColor: FoodScannerTokens.primary,
                          backgroundColor: Colors.white,
                          label: Text(
                            adj.labelAr,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w600,
                              color: FoodScannerTokens.inkPrimary,
                            ),
                          ),
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            onToggleQuickAdjustment(adj.id);
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: 10.h),
        for (int i = 0; i < result.items.length; i++)
          _IngredientTile(
            item: result.items[i],
            onTap: () => showEditIngredientGramsDialog(
              context: context,
              item: result.items[i],
              onSaveGrams: (grams) => onEditIngredientGrams(i, grams),
              onRemove: () => onRemoveIngredient(i),
            ),
          ),
        SizedBox(height: 6.h),
        SizedBox(
          height: 48.h,
          child: OutlinedButton.icon(
            onPressed: onAddMissingIngredient,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: Text(
              'إضافة مكوّن ناقص (عيش، زيت، صوص، مشروب) — مجاني',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: FoodScannerTokens.navyDark,
              side: const BorderSide(color: FoodScannerTokens.borderSubtle),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IngredientTile extends StatelessWidget {
  final ScannedFoodItem item;
  final VoidCallback onTap;

  const _IngredientTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isAr = isArabicLocale(context);
    final name = (!isAr && item.nameEn.isNotEmpty) ? item.nameEn : item.nameAr;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        margin: EdgeInsets.only(bottom: 8.h),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: FoodScannerTokens.surface,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: FoodScannerTokens.borderSubtle),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: FoodScannerTokens.inkPrimary,
                    ),
                  ),
                  Text(
                    '${item.approxWeightRangeAr} • P ${item.proteinG.toStringAsFixed(1)} • C ${item.carbsG.toStringAsFixed(1)} • F ${item.fatsG.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5.sp,
                      color: FoodScannerTokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: FoodScannerTokens.warningBg,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Text(
                '${item.calories.round()} س',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.sp,
                  fontWeight: FontWeight.bold,
                  color: FoodScannerTokens.warning,
                ),
              ),
            ),
            SizedBox(width: 6.w),
            Icon(Icons.tune_rounded, size: 18.sp, color: FoodScannerTokens.inkMuted),
          ],
        ),
      ),
    );
  }
}
