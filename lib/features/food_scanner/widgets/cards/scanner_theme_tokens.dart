import 'package:flutter/material.dart';
import 'package:team_ar/core/theme/app_colors.dart';

/// Semantic design tokens for the Food & Water Smart Scanner V3.
/// Enforces consistent brand hierarchy and 8pt spacing rhythm.
class FoodScannerTokens {
  FoodScannerTokens._();

  // Brand & Surfaces
  static const Color navyDark = Color(0xFF0F2744);
  static const Color navyMid = Color(0xFF1B3B63);
  static const Color canvas = Color(0xFFF8FAFC);
  static const Color surface = Colors.white;
  static const Color surfaceSubtle = Color(0xFFF1F5F9);
  static const Color borderSubtle = Color(0xFFE2E8F0);

  // Typography
  static const Color inkPrimary = Color(0xFF0F172A);
  static const Color inkSecondary = Color(0xFF475569);
  static const Color inkMuted = Color(0xFF64748B);

  // Semantic Functional Accents (4-color disciplined system)
  static const Color primary = AppColors.newPrimaryColor;
  static const Color success = Color(0xFF059669);
  static const Color successBg = Color(0xFFECFDF5);
  static const Color warning = Color(0xFFD97706);
  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color water = Color(0xFF0284C7);
  static const Color waterBg = Color(0xFFF0F9FF);

  // Macro Functional Colors
  static const Color protein = Color(0xFF2563EB);
  static const Color carbs = Color(0xFFD97706);
  static const Color fats = Color(0xFFDC2626);
  static const Color fiber = Color(0xFF059669);
  static const Color sugar = Color(0xFF7C3AED);
}
