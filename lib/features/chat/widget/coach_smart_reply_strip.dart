import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/chat/services/coach_ai_copilot_service.dart';

/// Compact COACH-ONLY horizontal quick-reply strip above the chat input bar.
/// Never rendered for trainee accounts.
class CoachSmartReplyStrip extends StatelessWidget {
  final List<CoachReplySuggestion> suggestions;
  final bool isLoading;
  final ValueChanged<CoachReplySuggestion> onSelect;
  final VoidCallback onRefresh;

  const CoachSmartReplyStrip({
    super.key,
    required this.suggestions,
    required this.isLoading,
    required this.onSelect,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (!isLoading && suggestions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(10.w, 6.h, 10.w, 6.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border(
          top: BorderSide(color: Colors.grey.withValues(alpha: 0.16)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 14.sp,
                color: AppColors.newPrimaryColor,
              ),
              SizedBox(width: 5.w),
              Text(
                isLoading ? 'جاري تجهيز اقتراحات رد...' : 'اقتراحات رد جاهزة (لك فقط)',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF334155),
                ),
              ),
              const Spacer(),
              if (!isLoading)
                InkWell(
                  onTap: onRefresh,
                  borderRadius: BorderRadius.circular(8.r),
                  child: Padding(
                    padding: EdgeInsets.all(2.r),
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 16.sp,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 5.h),
          if (isLoading)
            SizedBox(
              height: 28.h,
              child: const Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: suggestions.map((item) {
                  return Padding(
                    padding: EdgeInsetsDirectional.only(end: 6.w),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12.r),
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onSelect(item);
                        },
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          constraints: BoxConstraints(maxWidth: 245.w),
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 7.h,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: AppColors.newPrimaryColor
                                  .withValues(alpha: 0.28),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.tone,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 9.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.newPrimaryColor,
                                ),
                              ),
                              Text(
                                item.text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11.sp,
                                  height: 1.25,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
