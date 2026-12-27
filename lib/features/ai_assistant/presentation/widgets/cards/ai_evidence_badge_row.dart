import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_fusion_models.dart';

/// Displays verifiable SQL proof (period, data-point count, confidence, and
/// explicit limitations) under every Coach/Trainee insight card.
class AiEvidenceBadgeRow extends StatelessWidget {
  final AiEvidenceEnvelopeData evidence;
  const AiEvidenceBadgeRow({super.key, required this.evidence});

  @override
  Widget build(BuildContext context) {
    final badgeColor = switch (evidence.confidence.toLowerCase()) {
      'high' => const Color(0xFF059669),
      'low' => const Color(0xFFDC2626),
      _ => const Color(0xFFD97706),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6.w,
          runSpacing: 4.h,
          children: [
            _Chip(
              label: evidence.confidenceLabelAr,
              color: badgeColor,
            ),
            _Chip(
              label: '${evidence.dataPointsCount} نقطة بيانات / ${evidence.periodDays} يوم',
              color: const Color(0xFF475569),
            ),
            if (evidence.mealsLogged7d > 0)
              _Chip(
                label: '${evidence.mealsLogged7d} وجبات مسجلة (7أيام)',
                color: const Color(0xFF0F766E),
              ),
          ],
        ),
        if (evidence.limitations.trim().isNotEmpty) ...[
          SizedBox(height: 4.h),
          Text(
            'ملاحظة البيانات: ${evidence.limitations}',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 9.5.sp,
              color: const Color(0xFF9A3412),
            ),
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.5.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 9.5.sp,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
