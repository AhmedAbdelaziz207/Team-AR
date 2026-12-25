import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';

class AiLoadingSkeleton extends StatelessWidget {
  final int rows;
  const AiLoadingSkeleton({super.key, this.rows = 3});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        rows,
        (_) => Container(
          height: 68.h,
          width: double.infinity,
          margin: EdgeInsets.only(bottom: 10.h),
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0).withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(14.r),
          ),
        ),
      ),
    );
  }
}

class AiEmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const AiEmptyCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 22.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32.sp, color: const Color(0xFF94A3B8)),
          SizedBox(height: 8.h),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF334155),
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5.sp,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}

class AiErrorRetryCard extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const AiErrorRetryCard({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red[700], size: 22.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.sp,
                color: const Color(0xFF7F1D1D),
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(
                'إعادة المحاولة',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.newPrimaryColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Store-compliance feedback bar (thumbs up / thumbs down / report wrong output).
class AiResponseFeedbackBar extends StatelessWidget {
  final VoidCallback onHelpful;
  final VoidCallback onNotHelpful;
  final VoidCallback onReport;
  final VoidCallback? onSpeak;

  const AiResponseFeedbackBar({
    super.key,
    required this.onHelpful,
    required this.onNotHelpful,
    required this.onReport,
    this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.zero,
          tooltip: 'مفيد',
          icon: Icon(Icons.thumb_up_outlined, size: 15.sp, color: const Color(0xFF64748B)),
          onPressed: onHelpful,
        ),
        IconButton(
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.zero,
          tooltip: 'غير مفيد',
          icon: Icon(Icons.thumb_down_outlined, size: 15.sp, color: const Color(0xFF64748B)),
          onPressed: onNotHelpful,
        ),
        if (onSpeak != null)
          IconButton(
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            tooltip: 'استماع',
            icon: Icon(Icons.volume_up_outlined, size: 16.sp, color: const Color(0xFF64748B)),
            onPressed: onSpeak,
          ),
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: EdgeInsets.symmetric(horizontal: 6.w),
            minimumSize: const Size(0, 28),
          ),
          onPressed: onReport,
          icon: Icon(Icons.flag_outlined, size: 13.sp, color: Colors.red[600]),
          label: Text(
            'بلّغ عن رد غلط',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.sp,
              color: Colors.red[700],
            ),
          ),
        ),
      ],
    );
  }
}
