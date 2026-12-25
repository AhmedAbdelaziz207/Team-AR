import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';

import '../../../core/routing/routes.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/safe_tr.dart';
import '../../home/model/user_data.dart';
import '../../../core/utils/app_constants.dart';
import 'package:team_ar/features/payment/screens/payment_screen.dart';

class SubscriptionDetailsScreen extends StatelessWidget {
  final UserData userData;

  const SubscriptionDetailsScreen({
    super.key,
    required this.userData,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text(
          safeTr('sub.detailsTitle',
              fallback: 'تفاصيل الاشتراك', context: context),
          style: TextStyle(
            color: AppColors.black,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            fontFamily: "Cairo",
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios,
            color: AppColors.black,
            size: 20.sp,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: FutureBuilder<SubscriptionStatus>(
        future: SubscriptionService.checkSubscriptionStatus(userData),
        builder: (context, statusSnapshot) {
          if (statusSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!statusSnapshot.hasData) {
            return Center(
              child: Text(
                safeTr('common.errorLoadingData',
                    fallback: 'خطأ في تحميل البيانات', context: context),
              ),
            );
          }

          final status = statusSnapshot.data!;
          final daysRemaining = SubscriptionService.getDaysRemaining(userData);

          // Auto-redirect to payment if expiring soon or expired
          if (status == SubscriptionStatus.expiringSoon || status == SubscriptionStatus.expired) {
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              final userId = await SharedPreferencesHelper.getString(AppConstants.userId);
              if (!context.mounted) return;
              if (userId != null && userId.isNotEmpty) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PaymentScreen(
                      userId: userId,
                    ),
                  ),
                );
              } else {
                // Fallback to plans if no user id
                Navigator.pushReplacementNamed(context, Routes.subscriptionPlans);
              }
            });
            return const SizedBox.shrink();
          }

          return _buildContent(context, status, daysRemaining);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, SubscriptionStatus status, int daysRemaining) {
    final startDate = DateTime.parse(userData.startPackage!);
    final endDate = DateTime.parse(userData.endPackage!);
    final totalDays = endDate.difference(startDate).inDays;
    final usedDays = totalDays - daysRemaining;
    final progress = totalDays > 0 ? usedDays / totalDays : 0.0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // بطاقة حالة الاشتراك
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.newPrimaryColor,
                  AppColors.newPrimaryColor.withValues(alpha: 0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(15.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _getStatusIcon(status),
                      color: AppColors.white,
                      size: 24.sp,
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      _getStatusTitle(status),
                      style: TextStyle(
                        color: AppColors.white,
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w600,
                        fontFamily: "Cairo",
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Text(
                  safeTr(
                    'sub.packageLabel',
                    fallback: 'باقة ${userData.packageId}',
                    args: ['${userData.packageId}'],
                    context: context,
                  ),
                  style: TextStyle(
                    color: AppColors.white.withValues(alpha: 0.9),
                    fontSize: 14.sp,
                    fontFamily: "Cairo",
                  ),
                ),
                SizedBox(height: 5.h),
                Text(
                  daysRemaining == 1
                      ? safeTr(
                          'sub.dayLeftSingle',
                          fallback: 'متبقي $daysRemaining يوم',
                          args: ['$daysRemaining'],
                          context: context,
                        )
                      : safeTr(
                          'sub.daysLeftCount',
                          fallback: 'متبقي $daysRemaining أيام',
                          args: ['$daysRemaining'],
                          context: context,
                        ),
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                    fontFamily: "Cairo",
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 20.h),

          // شريط التقدم
          Text(
            safeTr('sub.durationTitle',
                fallback: 'مدة الاشتراك', context: context),
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
              fontFamily: "Cairo",
            ),
          ),
          SizedBox(height: 10.h),

          Container(
            padding: EdgeInsets.all(15.w),
            decoration: BoxDecoration(
              color: AppColors.grey.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      safeTr('sub.usedDaysTitle',
                          fallback: 'الأيام المستخدمة', context: context),
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.grey,
                        fontFamily: "Cairo",
                      ),
                    ),
                    Text(
                      safeTr(
                        'sub.usedOfTotal',
                        fallback: '$usedDays من $totalDays يوم',
                        args: ['$usedDays', '$totalDays'],
                        context: context,
                      ),
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: AppColors.black,
                        fontFamily: "Cairo",
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppColors.grey.withValues(alpha: 0.3),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      status == SubscriptionStatus.expiringSoon
                          ? Colors.orange
                          : AppColors.newPrimaryColor,
                    ),
                    minHeight: 8.h,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 20.h),

          // تفاصيل الاشتراك
          Text(
            safeTr('sub.detailsTitle',
                fallback: 'تفاصيل الاشتراك', context: context),
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.black,
              fontFamily: "Cairo",
            ),
          ),
          SizedBox(height: 10.h),

          _buildDetailRow(
            safeTr('sub.startDate', fallback: 'تاريخ البداية', context: context),
            DateFormat('dd/MM/yyyy').format(startDate),
          ),
          _buildDetailRow(
            safeTr('sub.endDate', fallback: 'تاريخ النهاية', context: context),
            DateFormat('dd/MM/yyyy').format(endDate),
          ),
          _buildDetailRow(
            safeTr('sub.totalDuration',
                fallback: 'المدة الإجمالية', context: context),
            totalDays == 1
                ? safeTr('sub.totalDaysSingle',
                    fallback: '1 يوم', context: context)
                : safeTr(
                    'sub.totalDaysCount',
                    fallback: '$totalDays يوم',
                    args: ['$totalDays'],
                    context: context,
                  ),
          ),
          _buildDetailRow(
            safeTr('sub.planNumber', fallback: 'رقم الباقة', context: context),
            '${userData.packageId}',
          ),

          SizedBox(height: 30.h),

          // أزرار الإجراءات
          if (status == SubscriptionStatus.expiringSoon ||
              status == SubscriptionStatus.expired)
            // تعديل زر تجديد الاشتراك
            SizedBox(
              width: double.infinity,
              height: 50.h,
              child: ElevatedButton(
                onPressed: () {
                  
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.newPrimaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                child: Text(
                  safeTr('sub.renewSubscription',
                      fallback: 'تجديد الاشتراك', context: context),
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                    fontFamily: "Cairo",
                  ),
                ),
              ),
            ),

          SizedBox(height: 10.h),

          SizedBox(
            width: double.infinity,
            height: 50.h,
            child: OutlinedButton(
              onPressed: () {
                Navigator.pushNamed(context, Routes.subscriptionPlans);
              },
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.newPrimaryColor, width: 1.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              child: Text(
                safeTr('sub.viewPlans',
                    fallback: 'عرض الباقات', context: context),
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.newPrimaryColor,
                  fontFamily: "Cairo",
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14.sp,
              color: AppColors.grey,
              fontFamily: "Cairo",
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.black,
              fontFamily: "Cairo",
            ),
          ),
        ],
      ),
    );
  }

  IconData _getStatusIcon(SubscriptionStatus status) {
    switch (status) {
      case SubscriptionStatus.active:
        return Icons.check_circle;
      case SubscriptionStatus.expiringSoon:
        return Icons.access_time;
      case SubscriptionStatus.expired:
        return Icons.error;
    }
  }

  String _getStatusTitle(SubscriptionStatus status) {
    switch (status) {
      case SubscriptionStatus.active:
        return safeTr('sub.activeStatus', fallback: 'الاشتراك نشط');
      case SubscriptionStatus.expiringSoon:
        return safeTr('sub.expiringSoonStatus', fallback: 'قارب على الانتهاء');
      case SubscriptionStatus.expired:
        return safeTr('sub.expiredStatus', fallback: 'انتهى الاشتراك');
    }
  }
}