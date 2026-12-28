import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/nutrition_format.dart';
import 'package:team_ar/features/food_scanner/services/verified_arabic_food_db.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Opens an instant zero-AI search sheet over the curated Egyptian/Arab & sports
/// nutrition DB. Used both for fast meal logging and adding missing ingredients.
Future<({VerifiedFoodEntry entry, double grams})?> showVerifiedFoodSearchSheet({
  required BuildContext context,
  String? title,
}) {
  return showModalBottomSheet<({VerifiedFoodEntry entry, double grams})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: FoodScannerTokens.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
    ),
    builder: (_) => _VerifiedFoodSearchSheet(title: title),
  );
}

class _VerifiedFoodSearchSheet extends StatefulWidget {
  final String? title;

  const _VerifiedFoodSearchSheet({this.title});

  @override
  State<_VerifiedFoodSearchSheet> createState() =>
      _VerifiedFoodSearchSheetState();
}

class _VerifiedFoodSearchSheetState extends State<_VerifiedFoodSearchSheet> {
  static const List<String> _categories = [
    '',
    'بروتين',
    'كارب',
    'أكلات مصرية',
    'مياه ومشروبات',
    'دهون وإضافات',
    'فواكه وسناك',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _gramsCtrl = TextEditingController();
  String _selectedCat = '';
  VerifiedFoodEntry? _picked;
  double _grams = 100;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _gramsCtrl.dispose();
    super.dispose();
  }

  void _selectEntry(VerifiedFoodEntry entry) {
    HapticFeedback.selectionClick();
    setState(() {
      _picked = entry;
      _grams = entry.defaultServingG;
      _gramsCtrl.text = _grams.round().toString();
    });
  }

  void _stepGrams(double delta) {
    final next = (_grams + delta).clamp(5.0, 2500.0);
    setState(() {
      _grams = next;
      _gramsCtrl.text = next.round().toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = VerifiedArabicFoodDb.search(
      _searchCtrl.text,
      categoryAr: _selectedCat.isEmpty ? null : _selectedCat,
    );
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h + bottomInset),
        child: Column(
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
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title ??
                        safeTr(
                          'foodScanner.verifiedDbTitle',
                          fallback: 'قاعدة الأطعمة الموثّقة (دقة 98% — مجاني ⚡)',
                          context: context,
                        ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.bold,
                      color: FoodScannerTokens.inkPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontFamily: 'Cairo', fontSize: 13.sp),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: safeTr(
                  'foodScanner.searchFoodHint',
                  fallback: 'ابحث: صدر دجاج، أرز، كشري، فول، جبنة قريش، مياه...',
                  context: context,
                ),
                hintStyle: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.sp,
                  color: FoodScannerTokens.inkMuted,
                ),
                filled: true,
                fillColor: FoodScannerTokens.surfaceSubtle,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 8.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final selected = _selectedCat == cat;
                  final label = cat.isEmpty ? 'الكل' : cat;
                  return Padding(
                    padding: EdgeInsetsDirectional.only(end: 6.w),
                    child: ChoiceChip(
                      label: Text(
                        label,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          color: selected
                              ? Colors.white
                              : FoodScannerTokens.inkPrimary,
                        ),
                      ),
                      selected: selected,
                      selectedColor: FoodScannerTokens.navyDark,
                      backgroundColor: FoodScannerTokens.surfaceSubtle,
                      onSelected: (_) => setState(() => _selectedCat = cat),
                    ),
                  );
                }).toList(),
              ),
            ),
            SizedBox(height: 8.h),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد نتائج مطابقة — جرّب اسم صنف آخر',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.sp,
                          color: FoodScannerTokens.inkMuted,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => SizedBox(height: 6.h),
                      itemBuilder: (context, index) {
                        final entry = results[index];
                        final isSelected = _picked?.id == entry.id;
                        final unit = entry.isDrink ? 'مل' : 'جم';
                        return InkWell(
                          onTap: () => _selectEntry(entry),
                          borderRadius: BorderRadius.circular(12.r),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 10.h,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? FoodScannerTokens.primary
                                      .withValues(alpha: 0.08)
                                  : FoodScannerTokens.surface,
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: isSelected
                                    ? FoodScannerTokens.primary
                                    : FoodScannerTokens.borderSubtle,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  entry.isDrink
                                      ? Icons.water_drop_rounded
                                      : Icons.restaurant_rounded,
                                  color: entry.isDrink
                                      ? FoodScannerTokens.water
                                      : FoodScannerTokens.navyDark,
                                  size: 20.sp,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.nameAr,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 13.sp,
                                          fontWeight: FontWeight.bold,
                                          color: FoodScannerTokens.inkPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${entry.servingHintAr} • ب ${NutritionFormat.grams(entry.proteinPer100)} • ك ${NutritionFormat.grams(entry.carbsPer100)} • د ${NutritionFormat.grams(entry.fatsPer100)} / 100$unit',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Cairo',
                                          fontSize: 10.sp,
                                          color: FoodScannerTokens.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                Text(
                                  NutritionFormat.kcal(entry.kcalPer100 * entry.defaultServingG / 100),
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w800,
                                    color: FoodScannerTokens.accentAlt,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (_picked != null) ...[
              const Divider(height: 16),
              _PickedQuantityFooter(
                entry: _picked!,
                grams: _grams,
                gramsCtrl: _gramsCtrl,
                onStep: _stepGrams,
                onTyped: (v) {
                  final parsed = double.tryParse(v.trim());
                  if (parsed != null && parsed > 0) {
                    setState(() => _grams = parsed.clamp(1.0, 3000.0));
                  }
                },
                onConfirm: () {
                  HapticFeedback.mediumImpact();
                  Navigator.of(context).pop((entry: _picked!, grams: _grams));
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PickedQuantityFooter extends StatelessWidget {
  final VerifiedFoodEntry entry;
  final double grams;
  final TextEditingController gramsCtrl;
  final ValueChanged<double> onStep;
  final ValueChanged<String> onTyped;
  final VoidCallback onConfirm;

  const _PickedQuantityFooter({
    required this.entry,
    required this.grams,
    required this.gramsCtrl,
    required this.onStep,
    required this.onTyped,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final unit = entry.isDrink ? 'مل' : 'جم';
    final item = entry.toScannedItem(grams);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _StepChip(label: '-25', onTap: () => onStep(-25)),
            SizedBox(width: 6.w),
            Expanded(
              child: TextField(
                controller: gramsCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                onChanged: onTyped,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  suffixText: unit,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
              ),
            ),
            SizedBox(width: 6.w),
            _StepChip(label: '+25', onTap: () => onStep(25)),
            SizedBox(width: 6.w),
            _StepChip(label: '+50', onTap: () => onStep(50)),
          ],
        ),
        SizedBox(height: 8.h),
        SizedBox(
          height: 48.h,
          child: ElevatedButton.icon(
            onPressed: onConfirm,
            icon: const Icon(Icons.check_circle_rounded),
            label: Text(
              'إضافة ${entry.nameAr} (${NutritionFormat.kcal(item.calories)} • ب ${NutritionFormat.grams(item.proteinG)})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: FoodScannerTokens.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StepChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _StepChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: FoodScannerTokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5.sp,
            fontWeight: FontWeight.bold,
            color: FoodScannerTokens.inkPrimary,
          ),
        ),
      ),
    );
  }
}
