import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';

/// Opens a bottom sheet allowing exact gram calibration or removal of a
/// single identified ingredient for >95% portion accuracy.
Future<void> showEditIngredientGramsDialog({
  required BuildContext context,
  required ScannedFoodItem item,
  required ValueChanged<double> onSaveGrams,
  required VoidCallback onRemove,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (sheetCtx) => _EditIngredientSheet(
      item: item,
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
  final ValueChanged<double> onSaveGrams;
  final VoidCallback onRemove;

  const _EditIngredientSheet({
    required this.item,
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

  void _stepGrams(double delta) {
    final next = (_currentGrams + delta).clamp(1.0, 2000.0);
    setState(() {
      _currentGrams = next;
      _gramsCtrl.text = next.toStringAsFixed(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.item.scaledToGrams(_currentGrams);
    final isAr = isArabicLocale(context);
    final itemName = (!isAr && widget.item.nameEn.isNotEmpty)
        ? widget.item.nameEn
        : widget.item.nameAr;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18.w,
        16.h,
        18.w,
        MediaQuery.of(context).viewInsets.bottom + 18.h,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(4.r),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            safeTr(
              'foodScanner.editIngredientTitle',
              args: [itemName],
              fallback: 'تعديل كمية «$itemName»',
              context: context,
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              _DeltaButton(label: '-25', onTap: () => _stepGrams(-25)),
              SizedBox(width: 5.w),
              _DeltaButton(label: '-10', onTap: () => _stepGrams(-10)),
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
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    suffixText: safeTr('common.gramsUnit', fallback: 'جم', context: context),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 6.w),
              _DeltaButton(label: '+10', onTap: () => _stepGrams(10)),
              SizedBox(width: 5.w),
              _DeltaButton(label: '+25', onTap: () => _stepGrams(25)),
            ],
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Text(
              safeTr(
                'foodScanner.previewMacroLine',
                args: [
                  preview.calories.toStringAsFixed(0),
                  preview.proteinG.toStringAsFixed(1),
                  preview.carbsG.toStringAsFixed(1),
                  preview.fatsG.toStringAsFixed(1),
                ],
                fallback:
                    'المعاينة: ${preview.calories.toStringAsFixed(0)} سعرة • P ${preview.proteinG.toStringAsFixed(1)}g • C ${preview.carbsG.toStringAsFixed(1)}g • F ${preview.fatsG.toStringAsFixed(1)}g',
                context: context,
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF334155),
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
                  label: Text(
                    safeTr(
                      'foodScanner.removeIngredient',
                      fallback: 'حذف المكوّن',
                      context: context,
                    ),
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    padding: EdgeInsets.symmetric(vertical: 11.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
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
                  label: Text(
                    safeTr(
                      'foodScanner.savePortion',
                      fallback: 'حفظ الكمية',
                      context: context,
                    ),
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.newPrimaryColor,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 11.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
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
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10.5.sp,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
      ),
    );
  }
}
