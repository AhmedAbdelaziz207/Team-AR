import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/services/subscription_service.dart';
import 'package:team_ar/core/services/logger_service.dart';

class SubscriptionExpiredScreen extends StatefulWidget {
  final String? userEmail;
  final String? endDate;

  const SubscriptionExpiredScreen({
    super.key,
    this.userEmail,
    this.endDate,
  });

  @override
  State<SubscriptionExpiredScreen> createState() =>
      _SubscriptionExpiredScreenState();
}

class _SubscriptionExpiredScreenState extends State<SubscriptionExpiredScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  final LoggerService _logger = LoggerService();

  @override
  void initState() {
    super.initState();
    _logger.info(
        'Subscription expired screen opened for user: ${widget.userEmail ?? "unknown"}');
    _setupAnimations();
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    ));

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _animationController.forward();
  }

  String _getFormattedEndDate() {
    if (widget.endDate == null || widget.endDate!.isEmpty) {
      return '';
    }

    try {
      DateTime endDate = DateTime.parse(widget.endDate!);
      final dateStr = '${endDate.day}/${endDate.month}/${endDate.year}';
      return safeTr(
        'sub.expiredOn',
        fallback: 'انتهى في: $dateStr',
        args: [dateStr],
        context: context,
      );
    } catch (e) {
      return '';
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false,
      child: Builder(
        builder: (context) {
          // iOS: Skip expired screen (subscription managed externally)
          if (AppConstants.isReleasedValue) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  Routes.rootScreen,
                  (route) => false,
                );
              }
            });
            return const Scaffold(
              backgroundColor: AppColors.white,
              body: Center(child: CircularProgressIndicator()),
            );
          }

          return Scaffold(
            backgroundColor: AppColors.white,
            body: SafeArea(
              child: AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Opacity(
                      opacity: _opacityAnimation.value,
                      child: Padding(
                        padding: EdgeInsets.all(20.w),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // أيقونة التحذير المتحركة
                            Container(
                              width: 120.w,
                              height: 120.w,
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.red.withValues(alpha: 0.1),
                                    Colors.red.withValues(alpha: 0.05),
                                  ],
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.warning_amber_rounded,
                                size: 60.sp,
                                color: Colors.red,
                              ),
                            ),
                            SizedBox(height: 30.h),
                            // عنوان رئيسي
                            Text(
                              safeTr('sub.membershipExpiredTitle',
                                  fallback: 'انتهت العضوية', context: context),
                              style: TextStyle(
                                fontSize: 28.sp,
                                fontWeight: FontWeight.bold,
                                color: AppColors.black,
                                fontFamily: "Cairo",
                              ),
                              textAlign: TextAlign.center,
                            ),
                            // عرض تاريخ الانتهاء إن وُجد
                            if (widget.endDate != null &&
                                widget.endDate!.isNotEmpty) ...[
                              SizedBox(height: 8.h),
                              Text(
                                _getFormattedEndDate(),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.red,
                                  fontFamily: "Cairo",
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                            SizedBox(height: 15.h),
                            // رسالة توضيحية
                            Container(
                              padding: EdgeInsets.all(16.w),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(10.r),
                                border: Border.all(
                                  color: Colors.grey.shade200,
                                  width: 1.w,
                                ),
                              ),
                              child: Text(
                                safeTr(
                                  'sub.membershipExpiredBody',
                                  fallback:
                                      'عذراً، لقد انتهت صلاحية عضويتك ولن تتمكن من استخدام التطبيق حتى تجديد العضوية.',
                                  context: context,
                                ),
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: AppColors.grey,
                                  fontFamily: "Cairo",
                                  height: 1.5,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            SizedBox(height: 40.h),
                            // زر إغلاق التطبيق
                            SizedBox(
                              width: double.infinity,
                              height: 50.h,
                              child: OutlinedButton(
                                onPressed: () {
                                  _logger.info('User clicked close app');
                                  _showCloseConfirmationDialog();
                                },
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                      color: AppColors.grey, width: 1.w),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10.r),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.exit_to_app,
                                      size: 20.sp,
                                      color: AppColors.grey,
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      safeTr('sub.closeAppTitle',
                                          fallback: 'إغلاق التطبيق',
                                          context: context),
                                      style: TextStyle(
                                        fontSize: 16.sp,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.grey,
                                        fontFamily: "Cairo",
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 30.h),
                            // معلومات الدعم
                            Container(
                              padding: EdgeInsets.all(16.w),
                              decoration: BoxDecoration(
                                color: AppColors.newPrimaryColor
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    safeTr('sub.needHelp',
                                        fallback: 'تحتاج مساعدة؟',
                                        context: context),
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.newPrimaryColor,
                                      fontFamily: "Cairo",
                                    ),
                                  ),
                                  SizedBox(height: 5.h),
                                  GestureDetector(
                                    onTap: () {
                                      _logger.info('User clicked support');
                                      // فتح صفحة الدعم
                                    },
                                    child: Text(
                                      safeTr('sub.contactSupportTeam',
                                          fallback: 'تواصل مع فريق الدعم',
                                          context: context),
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: AppColors.newPrimaryColor,
                                        fontFamily: "Cairo",
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCloseConfirmationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          safeTr('sub.closeAppTitle',
              fallback: 'إغلاق التطبيق', context: context),
          style: const TextStyle(
            fontFamily: "Cairo",
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          safeTr(
            'sub.closeAppConfirm',
            fallback: 'هل أنت متأكد من رغبتك في إغلاق التطبيق؟',
            context: context,
          ),
          style: const TextStyle(
            fontFamily: "Cairo",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              safeTr('common.cancel', fallback: 'إلغاء', context: context),
              style: const TextStyle(
                fontFamily: "Cairo",
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await SharedPreferencesHelper.removeAll();
              if (!context.mounted) return;
              Navigator.pop(context);
              SubscriptionService.closeApp();
            },
            child: Text(
              safeTr('common.close', fallback: 'إغلاق', context: context),
              style: const TextStyle(
                fontFamily: "Cairo",
                color: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
