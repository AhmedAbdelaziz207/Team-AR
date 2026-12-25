import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/capture_control_cards.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Collapsible 3-mode capture panel (Plate / Barcode+Label / Water+Drink) plus
/// plate-size scale anchor, quick water presets, and zero-AI food DB search.
class ScannerCaptureSection extends StatelessWidget {
  final ScanMode selectedMode;
  final PlateSizeHint plateSizeHint;
  final bool isDisabled;
  final bool isExpanded;
  final TextEditingController noteController;
  final ValueChanged<ScanMode> onModeChanged;
  final ValueChanged<PlateSizeHint> onPlateSizeChanged;
  final ValueChanged<String> onNoteChanged;
  final ValueChanged<bool> onToggleExpand;
  final VoidCallback onCameraTap;
  final VoidCallback onGalleryTap;
  final VoidCallback onBarcodeTap;
  final VoidCallback onSearchDbTap;
  final ValueChanged<double> onQuickWaterTap;

  const ScannerCaptureSection({
    super.key,
    required this.selectedMode,
    required this.plateSizeHint,
    required this.isDisabled,
    required this.isExpanded,
    required this.noteController,
    required this.onModeChanged,
    required this.onPlateSizeChanged,
    required this.onNoteChanged,
    required this.onToggleExpand,
    required this.onCameraTap,
    required this.onGalleryTap,
    required this.onBarcodeTap,
    required this.onSearchDbTap,
    required this.onQuickWaterTap,
  });

  List<String> _quickNotes(BuildContext context) => [
        safeTr('foodScanner.noteNoOil', fallback: 'بدون زيت', context: context),
        safeTr('foodScanner.noteAirFried', fallback: 'قلاية هوائية', context: context),
        safeTr('foodScanner.noteGrilled', fallback: 'مشوي', context: context),
        safeTr('foodScanner.noteSkimMilk', fallback: 'لبن خالي الدسم', context: context),
        safeTr('foodScanner.noteBaladiBread', fallback: 'خبز بلدي', context: context),
      ];

  void _appendPreset(String preset, BuildContext context) {
    final current = noteController.text.trim();
    if (current.contains(preset)) return;
    final sep = isArabicLocale(context) ? '، ' : ', ';
    final updated = current.isEmpty ? preset : '$current$sep$preset';
    noteController.text = updated;
    noteController.selection = TextSelection.fromPosition(
      TextPosition(offset: updated.length),
    );
    onNoteChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    if (!isExpanded) {
      return CollapsedCaptureBar(
        isDisabled: isDisabled,
        onNewScanTap: () => onToggleExpand(true),
        onBarcodeTap: onBarcodeTap,
        onSearchDbTap: onSearchDbTap,
      );
    }

    final isLabel = selectedMode == ScanMode.label;
    final isWater = selectedMode == ScanMode.water;

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: FoodScannerTokens.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: ScannerModeTab(
                  icon: Icons.restaurant_rounded,
                  label: 'طبق',
                  selected: selectedMode == ScanMode.plate,
                  onTap: isDisabled ? null : () => onModeChanged(ScanMode.plate),
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: ScannerModeTab(
                  icon: Icons.qr_code_scanner_rounded,
                  label: 'باركود/ملصق',
                  selected: isLabel,
                  onTap: isDisabled ? null : () => onModeChanged(ScanMode.label),
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: ScannerModeTab(
                  icon: Icons.water_drop_rounded,
                  label: 'مياه/مشروب',
                  selected: isWater,
                  accent: FoodScannerTokens.water,
                  onTap: isDisabled ? null : () => onModeChanged(ScanMode.water),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          if (selectedMode == ScanMode.plate) ...[
            PlateScaleAnchorRow(
              selected: plateSizeHint,
              isDisabled: isDisabled,
              onChanged: onPlateSizeChanged,
            ),
            SizedBox(height: 8.h),
          ],
          if (isWater) ...[
            WaterQuickPresetsRow(
              isDisabled: isDisabled,
              onQuickWaterTap: onQuickWaterTap,
            ),
            SizedBox(height: 10.h),
          ],
          if (isLabel) ...[
            SizedBox(
              height: 50.h,
              child: ElevatedButton.icon(
                onPressed: isDisabled ? null : onBarcodeTap,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'مسح باركود المنتج (مجاني ⚡)',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.sp,
                      height: 1.25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: FoodScannerTokens.success,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13.r),
                  ),
                ),
              ),
            ),
            SizedBox(height: 8.h),
          ],
          TextField(
            controller: noteController,
            enabled: !isDisabled,
            onChanged: onNoteChanged,
            style: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
            decoration: InputDecoration(
              isDense: true,
              hintText: isWater
                  ? 'ملاحظة اختيارية: نصف الزجاجة، بدون سكر، حليب خالي الدسم...'
                  : isLabel
                      ? 'ملاحظة اختيارية: تناولت نصف العبوة / سكوبين...'
                      : 'ملاحظة لرفع الدقة (>96%): بدون زيت، قلاية هوائية، 150جم...',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                color: FoodScannerTokens.inkMuted,
              ),
              prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
              suffixIcon: noteController.text.isNotEmpty && !isDisabled
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        noteController.clear();
                        onNoteChanged('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: FoodScannerTokens.canvas,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: const BorderSide(color: FoodScannerTokens.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: const BorderSide(color: FoodScannerTokens.borderSubtle),
              ),
            ),
          ),
          if (selectedMode == ScanMode.plate) ...[
            SizedBox(height: 6.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickNotes(context)
                    .map(
                      (tag) => Padding(
                        padding: EdgeInsetsDirectional.only(end: 6.w),
                        child: ActionChip(
                          label: Text(
                            tag,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w600,
                              color: FoodScannerTokens.inkPrimary,
                            ),
                          ),
                          backgroundColor: FoodScannerTokens.surfaceSubtle,
                          side: BorderSide.none,
                          onPressed:
                              isDisabled ? null : () => _appendPreset(tag, context),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: isDisabled ? null : onCameraTap,
                  icon: const Icon(Icons.camera_alt_rounded, size: 20),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isWater
                          ? 'تصوير المشروب'
                          : isLabel
                              ? 'تصوير الملصق'
                              : 'تصوير الوجبة',
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5.sp,
                        height: 1.25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isWater
                        ? FoodScannerTokens.water
                        : FoodScannerTokens.primary,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, 52.h),
                    padding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13.r),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: isDisabled ? null : onGalleryTap,
                  icon: const Icon(Icons.photo_library_rounded, size: 19),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'المعرض',
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.sp,
                        height: 1.25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: FoodScannerTokens.navyDark,
                    side: const BorderSide(color: FoodScannerTokens.navyDark),
                    minimumSize: Size(0, 52.h),
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 10.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13.r),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          TextButton.icon(
            onPressed: isDisabled ? null : onSearchDbTap,
            icon: const Icon(Icons.bolt_rounded, size: 18),
            label: Text(
              'بحث سريع في قاعدة الأطعمة الموثّقة',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
