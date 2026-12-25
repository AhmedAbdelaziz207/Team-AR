import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Compact collapsed capture strip displayed after a scan succeeds.
class CollapsedCaptureBar extends StatelessWidget {
  final bool isDisabled;
  final VoidCallback onNewScanTap;
  final VoidCallback onBarcodeTap;
  final VoidCallback onSearchDbTap;

  const CollapsedCaptureBar({
    super.key,
    required this.isDisabled,
    required this.onNewScanTap,
    required this.onBarcodeTap,
    required this.onSearchDbTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: ElevatedButton.icon(
            onPressed: isDisabled ? null : onNewScanTap,
            icon: const Icon(Icons.camera_alt_rounded, size: 19),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'تصوير جديد',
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
              backgroundColor: FoodScannerTokens.primary,
              foregroundColor: Colors.white,
              minimumSize: Size(0, 50.h),
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          flex: 2,
          child: OutlinedButton.icon(
            onPressed: isDisabled ? null : onBarcodeTap,
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'باركود',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  height: 1.25,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: FoodScannerTokens.success,
              side: const BorderSide(color: FoodScannerTokens.success),
              minimumSize: Size(0, 50.h),
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
        ),
        SizedBox(width: 6.w),
        OutlinedButton(
          onPressed: isDisabled ? null : onSearchDbTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: FoodScannerTokens.navyDark,
            side: const BorderSide(color: FoodScannerTokens.borderSubtle),
            minimumSize: Size(48.w, 50.h),
            padding: EdgeInsets.symmetric(horizontal: 10.w),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
          child: const Icon(Icons.search_rounded, size: 20),
        ),
      ],
    );
  }
}

class ScannerModeTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color? accent;
  final VoidCallback? onTap;

  const ScannerModeTab({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = accent ?? FoodScannerTokens.navyDark;
    return Material(
      color: selected ? activeBg : FoodScannerTokens.surfaceSubtle,
      borderRadius: BorderRadius.circular(12.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 6.w),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15.sp,
                color: selected ? Colors.white : FoodScannerTokens.inkSecondary,
              ),
              SizedBox(width: 4.w),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.sp,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : FoodScannerTokens.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlateScaleAnchorRow extends StatelessWidget {
  final PlateSizeHint selected;
  final bool isDisabled;
  final ValueChanged<PlateSizeHint> onChanged;

  const PlateScaleAnchorRow({
    super.key,
    required this.selected,
    required this.isDisabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const items = [
      (PlateSizeHint.small, 'طبق صغير 20سم'),
      (PlateSizeHint.medium, 'متوسط 26سم'),
      (PlateSizeHint.large, 'كبير 30سم'),
    ];
    return Row(
      children: items.map((entry) {
        final isSel = selected == entry.$1;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 2.w),
            child: InkWell(
              onTap: isDisabled
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onChanged(entry.$1);
                    },
              borderRadius: BorderRadius.circular(9.r),
              child: Container(
                padding: EdgeInsets.symmetric(vertical: 7.h),
                decoration: BoxDecoration(
                  color: isSel
                      ? FoodScannerTokens.primary.withValues(alpha: 0.12)
                      : FoodScannerTokens.canvas,
                  borderRadius: BorderRadius.circular(9.r),
                  border: Border.all(
                    color: isSel
                        ? FoodScannerTokens.primary
                        : FoodScannerTokens.borderSubtle,
                  ),
                ),
                child: Text(
                  entry.$2,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 10.sp,
                    fontWeight: FontWeight.bold,
                    color: isSel
                        ? FoodScannerTokens.primary
                        : FoodScannerTokens.inkSecondary,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class WaterQuickPresetsRow extends StatelessWidget {
  final bool isDisabled;
  final ValueChanged<double> onQuickWaterTap;

  const WaterQuickPresetsRow({
    super.key,
    required this.isDisabled,
    required this.onQuickWaterTap,
  });

  @override
  Widget build(BuildContext context) {
    const presets = [
      (250.0, '🥤 كوب 250مل'),
      (500.0, '💧 500مل'),
      (600.0, '🧴 زجاجة 600مل'),
      (1500.0, '🫗 1.5 لتر'),
    ];
    return Wrap(
      spacing: 6.w,
      runSpacing: 6.h,
      children: presets.map((p) {
        return ActionChip(
          backgroundColor: FoodScannerTokens.waterBg,
          side: BorderSide(
            color: FoodScannerTokens.water.withValues(alpha: 0.35),
          ),
          label: Text(
            p.$2,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              color: FoodScannerTokens.navyDark,
            ),
          ),
          onPressed: isDisabled
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  onQuickWaterTap(p.$1);
                },
        );
      }).toList(),
    );
  }
}
