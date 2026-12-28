import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';
import 'package:team_ar/features/food_scanner/widgets/dialogs/edit_ingredient_grams_dialog.dart';

/// Above-the-fold editable ingredients & calibration section.
/// - Container size question row fixes low visual weight estimates in 1 tap.
/// - Shows per-ingredient confidence tier + concise Arabic reason.
/// - Offers 1-tap "حصتك المعتادة: X جم" when remembered in [UsualPortionStore].
/// - Strict 2-accent light theme, single unified `ScannerCard` style, unified units.
class IngredientsCalibrationSection extends StatelessWidget {
  final FoodScanResult result;
  final double portionMultiplier;
  final Map<String, UsualPortionEntry> usualPortions;
  final ValueChanged<ContainerSizeHint> onContainerSizeChanged;
  final ValueChanged<double> onPortionChanged;
  final ValueChanged<String> onToggleQuickAdjustment;
  final void Function(int index, double grams) onEditIngredientGrams;
  final ValueChanged<int> onRemoveIngredient;
  final VoidCallback onAddMissingIngredient;

  const IngredientsCalibrationSection({
    super.key,
    required this.result,
    required this.portionMultiplier,
    this.usualPortions = const {},
    required this.onContainerSizeChanged,
    required this.onPortionChanged,
    required this.onToggleQuickAdjustment,
    required this.onEditIngredientGrams,
    required this.onRemoveIngredient,
    required this.onAddMissingIngredient,
  });

  static const List<double> _portionOptions = [0.5, 1.0, 1.5, 2.0];

  @override
  Widget build(BuildContext context) {
    final showContainerQuestion =
        result.scanMode == ScanMode.plate && !result.sourceType.isZeroAi;

    return ScannerCard(
      padding: EdgeInsets.all(14.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'المكونات (${result.items.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w800,
                    color: FoodScannerTokens.inkPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onAddMissingIngredient,
                style: TextButton.styleFrom(
                  foregroundColor: FoodScannerTokens.primary,
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  minimumSize: Size(0, 36.h),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.add_rounded, size: 17.sp),
                label: Text(
                  'إضافة مكوّن',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (showContainerQuestion) ...[
            SizedBox(height: 6.h),
            Text(
              'حجم الوعاء؟ (لضبط الوزن بدقة)',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                color: FoodScannerTokens.inkMuted,
              ),
            ),
            SizedBox(height: 6.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ContainerSizeHint.values.map((hint) {
                  final selected = result.containerSizeHint == hint;
                  return Padding(
                    padding: EdgeInsetsDirectional.only(end: 6.w),
                    child: ChoiceChip(
                      label: Text(
                        hint.labelAr,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : FoodScannerTokens.inkPrimary,
                        ),
                      ),
                      selected: selected,
                      selectedColor: FoodScannerTokens.primary,
                      backgroundColor: FoodScannerTokens.surfaceSubtle,
                      side: BorderSide.none,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        onContainerSizeChanged(hint);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          SizedBox(height: 8.h),
          Wrap(
            spacing: 6.w,
            runSpacing: 4.h,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'الحصة:',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w600,
                  color: FoodScannerTokens.inkMuted,
                ),
              ),
              ..._portionOptions.map((factor) {
                final isSelected = factor == portionMultiplier;
                final label = factor == factor.roundToDouble()
                    ? '${factor.toInt()}×'
                    : '$factor×';
                return ChoiceChip(
                  label: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white
                          : FoodScannerTokens.inkPrimary,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: FoodScannerTokens.primary,
                  backgroundColor: FoodScannerTokens.surfaceSubtle,
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    onPortionChanged(factor);
                  },
                );
              }),
            ],
          ),
          if (result.quickAdjustments.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: result.quickAdjustments
                  .map(
                    (adj) => FilterChip(
                      selected: adj.applied,
                      selectedColor: FoodScannerTokens.accentAltSoft,
                      checkmarkColor: FoodScannerTokens.accentAlt,
                      backgroundColor: FoodScannerTokens.canvas,
                      side: BorderSide(
                        color: adj.applied
                            ? FoodScannerTokens.accentAltBorder
                            : FoodScannerTokens.borderSubtle,
                      ),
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
          SizedBox(height: 10.h),
          for (int i = 0; i < result.items.length; i++) ...[
            _IngredientRow(
              item: result.items[i],
              usualPortion:
                  UsualPortionStore.findFor(usualPortions, result.items[i].nameAr),
              onApplyUsual: (grams) => onEditIngredientGrams(i, grams),
              onTap: () => showEditIngredientGramsDialog(
                context: context,
                item: result.items[i],
                usualPortion: UsualPortionStore.findFor(
                  usualPortions,
                  result.items[i].nameAr,
                ),
                onSaveGrams: (grams) => onEditIngredientGrams(i, grams),
                onRemove: () => onRemoveIngredient(i),
              ),
            ),
            if (i < result.items.length - 1)
              const Divider(height: 14, color: FoodScannerTokens.borderSubtle),
          ],
        ],
      ),
    );
  }
}

class _IngredientRow extends StatelessWidget {
  final ScannedFoodItem item;
  final UsualPortionEntry? usualPortion;
  final ValueChanged<double> onApplyUsual;
  final VoidCallback onTap;

  const _IngredientRow({
    required this.item,
    required this.usualPortion,
    required this.onApplyUsual,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAr = isArabicLocale(context);
    final name = (!isAr && item.nameEn.isNotEmpty) ? item.nameEn : item.nameAr;
    final tier = item.confidenceTier;
    final confColor = tier == IngredientConfidenceTier.high
        ? FoodScannerTokens.primary
        : FoodScannerTokens.accentAlt;
    final showUsualChip = usualPortion != null &&
        (usualPortion!.grams - item.estimatedGrams).abs() >= 10;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FoodScannerTokens.chipRadius),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 4.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                      color: FoodScannerTokens.inkPrimary,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  NutritionFormat.kcalRange(
                    item.calories,
                    min: item.caloriesMin,
                    max: item.caloriesMax,
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.w800,
                    color: FoodScannerTokens.accentAlt,
                  ),
                ),
                SizedBox(width: 4.w),
                Icon(
                  Icons.edit_outlined,
                  size: 16.sp,
                  color: FoodScannerTokens.inkMuted,
                ),
              ],
            ),
            SizedBox(height: 2.h),
            Text(
              '${item.approxWeightRangeAr} • ب ${NutritionFormat.grams(item.proteinG)} • ك ${NutritionFormat.grams(item.carbsG)} • د ${NutritionFormat.grams(item.fatsG)}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5.sp,
                color: FoodScannerTokens.inkSecondary,
              ),
            ),
            SizedBox(height: 4.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 4.h,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: tier == IngredientConfidenceTier.high
                        ? FoodScannerTokens.primarySoft
                        : FoodScannerTokens.accentAltSoft,
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Text(
                    '${NutritionFormat.confidenceTierLabel(tier)} (${item.confidencePct}%)',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w700,
                      color: confColor,
                    ),
                  ),
                ),
                Text(
                  item.displayConfidenceReasonAr,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.sp,
                    color: FoodScannerTokens.inkMuted,
                  ),
                ),
                if (showUsualChip)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: FoodScannerTokens.primarySoft,
                    side: const BorderSide(color: FoodScannerTokens.primaryBorder),
                    label: Text(
                      'المعتاد: ${NutritionFormat.grams(usualPortion!.grams)}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 9.5.sp,
                        fontWeight: FontWeight.w700,
                        color: FoodScannerTokens.primary,
                      ),
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      onApplyUsual(usualPortion!.grams);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
