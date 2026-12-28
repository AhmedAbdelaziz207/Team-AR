import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/services/usual_portion_store.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Opens a clean light-theme bottom sheet for exact gram calibration, showing
/// the ingredient's confidence reason and 1-tap usual portion shortcut.
Future<void> showEditIngredientGramsDialog({
  required BuildContext context,
  required ScannedFoodItem item,
  UsualPortionEntry? usualPortion,
  required ValueChanged<double> onSaveGrams,
  required VoidCallback onRemove,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: FoodScannerTokens.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (sheetCtx) => _EditIngredientSheet(
      item: item,
      usualPortion: usualPortion,
      onSaveGrams: (grams) {
        Navigator.pop(sheetCtx);
        onSaveGrams(grams);
      },
      onRemove: () {
        Navigator.pop(sheetCtx);
        onRemove();
      },
    ),
  );
}

class _EditIngredientSheet extends StatefulWidget {
  final ScannedFoodItem item;
  final UsualPortionEntry? usualPortion;
  final ValueChanged<double> onSaveGrams;
  final VoidCallback onRemove;

  const _EditIngredientSheet({
    required this.item,
    this.usualPortion,
    required this.onSaveGrams,
    required this.onRemove,
  });

  @override
  State<_EditIngredientSheet> createState() => _EditIngredientSheetState();
}

class _EditIngredientSheetState extends State<_EditIngredientSheet> {
  late final TextEditingController _gramsCtrl;
  late double _currentGrams;

  @override
  void initState() {
    super.initState();
    _currentGrams = widget.item.estimatedGrams;
    _gramsCtrl = TextEditingController(text: _currentGrams.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _gramsCtrl.dispose();
    super.dispose();
  }

  void _setGrams(double next) {
    final clamped = next.clamp(1.0, 2000.0);
    setState(() {
      _currentGrams = clamped;
      _gramsCtrl.text = clamped.toStringAsFixed(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.item.scaledToGrams(
      _currentGrams,
      markUserAdjusted: true,
    );
    final isAr = isArabicLocale(context);
    final itemName = (!isAr && widget.item.nameEn.isNotEmpty)
        ? widget.item.nameEn
        : widget.item.nameAr;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18.w,
        14.h,
        18.w,
        MediaQuery.of(context).viewInsets.bottom + 18.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: FoodScannerTokens.borderSubtle,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              'تعديل كمية «$itemName»',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
                color: FoodScannerTokens.inkPrimary,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              '${NutritionFormat.confidenceTierLabel(widget.item.confidenceTier)} (${widget.item.confidencePct}%) • ${widget.item.displayConfidenceReasonAr}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                color: FoodScannerTokens.inkMuted,
              ),
            ),
            if (widget.usualPortion != null) ...[
              SizedBox(height: 8.h),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionChip(
                  backgroundColor: FoodScannerTokens.primarySoft,
                  side: const BorderSide(color: FoodScannerTokens.primaryBorder),
                  label: Text(
                    'استخدام حصتك المعتادة: ${NutritionFormat.grams(widget.usualPortion!.grams)}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: FoodScannerTokens.primary,
                    ),
                  ),
                  onPressed: () => _setGrams(widget.usualPortion!.grams),
                ),
              ),
            ],
            SizedBox(height: 12.h),
            Row(
              children: [
                _DeltaButton(label: '-25', onTap: () => _setGrams(_currentGrams - 25)),
                SizedBox(width: 5.w),
                _DeltaButton(label: '-10', onTap: () => _setGrams(_currentGrams - 10)),
                SizedBox(width: 6.w),
                Expanded(
                  child: TextField(
                    controller: _gramsCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.center,
                    onChanged: (v) {
                      final parsed = double.tryParse(v.trim());
                      if (parsed != null && parsed >= 0) {
                        setState(() => _currentGrams = parsed);
                      }
                    },
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: InputDecoration(
                      suffixText: NutritionFormat.gramUnitAr,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          FoodScannerTokens.controlRadius,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 6.w),
                _DeltaButton(label: '+10', onTap: () => _setGrams(_currentGrams + 10)),
                SizedBox(width: 5.w),
                _DeltaButton(label: '+25', onTap: () => _setGrams(_currentGrams + 25)),
              ],
            ),
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: FoodScannerTokens.canvas,
                borderRadius:
                    BorderRadius.circular(FoodScannerTokens.controlRadius),
                border: Border.all(color: FoodScannerTokens.borderSubtle),
              ),
              child: Text(
                'المعاينة: ${NutritionFormat.kcal(preview.calories)} • ب ${NutritionFormat.grams(preview.proteinG)} • ك ${NutritionFormat.grams(preview.carbsG)} • د ${NutritionFormat.grams(preview.fatsG)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: FoodScannerTokens.inkSecondary,
                ),
              ),
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.onRemove,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text(
                      'حذف',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: FoodScannerTokens.danger,
                      side: const BorderSide(color: FoodScannerTokens.dangerBorder),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          FoodScannerTokens.controlRadius,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => widget.onSaveGrams(_currentGrams),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'حفظ الكمية',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: FoodScannerTokens.primary,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          FoodScannerTokens.controlRadius,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeltaButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _DeltaButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: FoodScannerTokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10.5.sp,
            fontWeight: FontWeight.w700,
            color: FoodScannerTokens.inkPrimary,
          ),
        ),
      ),
    );
  }
}
