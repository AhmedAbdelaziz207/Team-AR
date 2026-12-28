import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/food_scanner/models/trainee_diet_context.dart';
import 'package:team_ar/features/food_scanner/widgets/cards/scanner_theme_tokens.dart';

/// Light-theme hydration summary shown inside the Hero Card for water & drink scans.
class HydrationHeroBox extends StatelessWidget {
  final FoodScanResult result;
  final TraineeDietContext? dietContext;

  const HydrationHeroBox({super.key, required this.result, this.dietContext});

  @override
  Widget build(BuildContext context) {
    final effectiveMl = result.effectiveHydrationMl;
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: FoodScannerTokens.primarySoft,
        borderRadius: BorderRadius.circular(FoodScannerTokens.controlRadius),
        border: Border.all(color: FoodScannerTokens.primaryBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.water_drop_rounded,
            color: FoodScannerTokens.primary,
            size: 24.sp,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '+${NutritionFormat.volumeMl(effectiveMl)} ترطيب فعلي',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                    color: FoodScannerTokens.inkPrimary,
                  ),
                ),
                if (result.containerLabelAr.isNotEmpty)
                  Text(
                    result.containerLabelAr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5.sp,
                      color: FoodScannerTokens.inkSecondary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Clean light-theme macro column inside the Hero Summary Card.
class HeroMacroBox extends StatelessWidget {
  final String label;
  final String value;
  final String subLabel;
  final Color accent;

  const HeroMacroBox({
    super.key,
    required this.label,
    required this.value,
    required this.subLabel,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: FoodScannerTokens.canvas,
        borderRadius: BorderRadius.circular(FoodScannerTokens.controlRadius),
        border: Border.all(color: FoodScannerTokens.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.sp,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          SizedBox(height: 2.h),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14.sp,
                fontWeight: FontWeight.w800,
                color: FoodScannerTokens.inkPrimary,
              ),
            ),
          ),
          if (subLabel.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                subLabel,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.sp,
                  color: FoodScannerTokens.inkMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Secondary micronutrients row shown ONLY inside collapsed Details.
/// Uses [NutritionFormat] so values match Hero and Ingredients identically.
class ExtendedMacrosGrid extends StatelessWidget {
  final FoodScanResult result;

  const ExtendedMacrosGrid({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final items = [
      ('ألياف', NutritionFormat.grams(result.fiberG), FoodScannerTokens.primary),
      ('دهون مشبعة', NutritionFormat.grams(result.saturatedFatG), FoodScannerTokens.accentAlt),
      ('سكريات', NutritionFormat.grams(result.sugarG), FoodScannerTokens.accentAlt),
      ('صوديوم', NutritionFormat.mg(result.sodiumMg), FoodScannerTokens.inkSecondary),
    ];

    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: items
          .map(
            (entry) => FractionallySizedBox(
              widthFactor: 0.47,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: FoodScannerTokens.canvas,
                  borderRadius:
                      BorderRadius.circular(FoodScannerTokens.chipRadius),
                  border: Border.all(color: FoodScannerTokens.borderSubtle),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        entry.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.sp,
                          color: FoodScannerTokens.inkSecondary,
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        entry.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w800,
                          color: entry.$3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
