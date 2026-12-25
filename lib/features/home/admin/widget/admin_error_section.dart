import 'package:flutter/material.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';

/// Displays an actionable error card when admin trainee loading fails.
class AdminNetworkErrorSection extends StatelessWidget {
  const AdminNetworkErrorSection({
    super.key,
    required this.errorMessage,
    required this.isRetrying,
    required this.onRetry,
    this.isAuthError = false,
    this.onReLogin,
  });

  final String errorMessage;
  final bool isRetrying;
  final VoidCallback onRetry;
  final bool isAuthError;
  final VoidCallback? onReLogin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(14.r),
              decoration: BoxDecoration(
                color: AppColors.red.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isAuthError
                    ? Icons.lock_clock_rounded
                    : Icons.cloud_off_rounded,
                color: AppColors.red,
                size: 34.sp,
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.black,
                    fontWeight: FontWeight.w600,
                    fontSize: 14.sp,
                    height: 1.45,
                  ),
            ),
            SizedBox(height: 16.h),
            if (isAuthError && onReLogin != null)
              ElevatedButton.icon(
                onPressed: isRetrying ? null : onReLogin,
                icon: const Icon(Icons.login_rounded, color: Colors.white),
                label: Text(
                  safeTr('common.login', fallback: 'تسجيل الدخول', context: context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryColor,
                  padding:
                      EdgeInsets.symmetric(horizontal: 22.w, vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: isRetrying ? null : onRetry,
                icon: isRetrying
                    ? SizedBox(
                        width: 16.w,
                        height: 16.w,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, color: Colors.white),
                label: Text(
                  isRetrying
                      ? safeTr('common.updating', fallback: 'جاري التحديث...', context: context)
                      : safeTr('common.retry', fallback: 'إعادة المحاولة', context: context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryColor,
                  padding:
                      EdgeInsets.symmetric(horizontal: 22.w, vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Non-destructive banner shown above cached trainees when live sync fails.
class AdminCachedDataBanner extends StatelessWidget {
  const AdminCachedDataBanner({
    super.key,
    required this.isRetrying,
    required this.onRetry,
  });

  final bool isRetrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wifi_off_rounded,
            color: Colors.amber[900],
            size: 20.sp,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              safeTr(
                'common.offlineCachedBanner',
                fallback: 'يتم عرض آخر بيانات محفوظة مؤقتاً بسبب تعذر الاتصال بالخادم.',
                context: context,
              ),
              style: TextStyle(
                color: Colors.amber[900],
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: isRetrying ? null : onRetry,
            child: Text(
              isRetrying ? '...' : safeTr('common.refresh', fallback: 'تحديث', context: context),
              style: TextStyle(
                color: AppColors.primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 12.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
