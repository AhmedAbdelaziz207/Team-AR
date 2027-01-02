import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Unified Arabic RTL Light-Theme tokens matching Team-AR's 10/10 Nutrition Camera.
/// Disciplined 2-accent palette:
/// 1) Primary (`#0D7A5F` emerald-teal): brand, coach actions, verified, in-plan.
/// 2) Secondary (`#B45309` warm amber): drafts, review, moderate alerts.
/// Red (`#DC2626`) is strictly reserved for medical safety, high-risk, and delete.
class AiCopilotTokens {
  AiCopilotTokens._();

  static const Color canvas = Color(0xFFF7F8FA);
  static const Color surface = Colors.white;
  static const Color surfaceSubtle = Color(0xFFF1F3F5);
  static const Color border = Color(0xFFE5E7EB);

  static const Color inkPrimary = Color(0xFF111827);
  static const Color inkSecondary = Color(0xFF4B5563);
  static const Color inkMuted = Color(0xFF6B7280);

  static const Color primary = Color(0xFF0D7A5F);
  static const Color primarySoft = Color(0xFFEDF7F4);
  static const Color primaryBorder = Color(0xFFB7E0D5);

  static const Color accent = Color(0xFFB45309);
  static const Color accentSoft = Color(0xFFFEF6EC);
  static const Color accentBorder = Color(0xFFF6D4A6);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  static double get cardRadius => 16.r;
  static double get controlRadius => 12.r;
  static double get pillRadius => 999.r;
}

/// Single consistent card shell across the entire Unified Copilot.
class CopilotCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;

  const CopilotCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      child: Material(
        color: color ?? AiCopilotTokens.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AiCopilotTokens.cardRadius),
          side: BorderSide(color: borderColor ?? AiCopilotTokens.border),
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.all(14.w),
          child: child,
        ),
      ),
    );
  }
}
