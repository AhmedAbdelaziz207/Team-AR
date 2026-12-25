import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';

/// Feature 15: Whitelisted metric answer card showing explicit source & period.
class AiMetricResultCard extends StatelessWidget {
  final AiMetricResultData metric;
  const AiMetricResultCard({super.key, required this.metric});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            metric.labelAr,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF166534),
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            metric.value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 26.sp,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            'المصدر: ${metric.source} • الفترة: ${metric.period}',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.sp,
              color: const Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}
