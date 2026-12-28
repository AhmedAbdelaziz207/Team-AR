import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Unified Arabic RTL Light-Theme Design System for the AI Nutrition Camera.
/// Disciplined 2-accent palette:
/// 1) Primary (`#0D7A5F` emerald-teal): actions, verified accuracy, hydration, in-plan.
/// 2) Secondary (`#B45309` warm amber): calories, uncertainty, needs-review.
/// Red (`#DC2626`) is strictly reserved for allergy danger, errors, and delete.
class FoodScannerTokens {
  FoodScannerTokens._();

  // Neutral Surfaces & Borders (Light Theme)
  static const Color canvas = Color(0xFFF7F8FA);
  static const Color surface = Colors.white;
  static const Color surfaceSubtle = Color(0xFFF1F3F5);
  static const Color borderSubtle = Color(0xFFE5E7EB);

  // Neutral Typography (WCAG AA compliant on white)
  static const Color inkPrimary = Color(0xFF111827);
  static const Color inkSecondary = Color(0xFF4B5563);
  static const Color inkMuted = Color(0xFF6B7280);

  // Accent 1: Emerald Teal (Primary Brand & Trust)
  static const Color primary = Color(0xFF0D7A5F);
  static const Color primarySoft = Color(0xFFEDF7F4);
  static const Color primaryBorder = Color(0xFFB7E0D5);

  // Accent 2: Warm Amber (Energy & Needs Review)
  static const Color accentAlt = Color(0xFFB45309);
  static const Color accentAltSoft = Color(0xFFFEF6EC);
  static const Color accentAltBorder = Color(0xFFF6D4A6);

  // Reserved Safety/Destructive Alert ONLY (Allergy, Error, Delete)
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  // Compatibility aliases mapped strictly inside the 2-accent light system
  static const Color navyDark = inkPrimary;
  static const Color navyMid = inkSecondary;
  static const Color success = primary;
  static const Color successBg = primarySoft;
  static const Color warning = accentAlt;
  static const Color warningBg = accentAltSoft;
  static const Color water = primary;
  static const Color waterBg = primarySoft;
  static const Color protein = primary;
  static const Color carbs = accentAlt;
  static const Color fats = inkSecondary;
  static const Color fiber = primary;
  static const Color sugar = accentAlt;

  // Consistent Spacing & Radii Rhythm (8pt Grid)
  static double get cardRadius => 16.r;
  static double get controlRadius => 12.r;
  static double get chipRadius => 10.r;
  static EdgeInsets get cardPadding => EdgeInsets.all(16.w);
  static EdgeInsets get screenPadding => EdgeInsets.all(16.w);
}

/// Single consistent card style used across the entire Nutrition Camera experience.
class ScannerCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? backgroundColor;
  final Color? borderColor;

  const ScannerCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(FoodScannerTokens.cardRadius);
    return Container(
      margin: margin,
      child: Material(
        color: backgroundColor ?? FoodScannerTokens.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: borderColor ?? FoodScannerTokens.borderSubtle,
            width: 1,
          ),
        ),
        child: Padding(
          padding: padding ?? FoodScannerTokens.cardPadding,
          child: child,
        ),
      ),
    );
  }
}
