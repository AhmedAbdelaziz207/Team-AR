import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/widgets/custom_app_bar.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_feature_gate.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/home/user/logic/user_cubit.dart';
import 'package:team_ar/features/home/user/widget/banner_carousel_slider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../subscription/screens/subscription_expired_screen.dart';
import '../../../notification/services/push_notifications_services.dart';
import '../widget/file_list.dart';
import '../widget/member_ship_card.dart';
import '../logic/user_state.dart';

class UserHomeScreen extends StatefulWidget {
  const UserHomeScreen({super.key});

  @override
  State<UserHomeScreen> createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  @override
  void initState() {
    loadData();
    FirebaseNotificationsServices.listenToTokenRefresh();

    super.initState();
  }

  Future<void> loadData() async {
    final userId = await SharedPreferencesHelper.getString(AppConstants.userId);
    if (!mounted || userId == null || userId.isEmpty) return;
    // استخدام getUser فقط إذا لم تكن البيانات محملة مسبقًا
    await context.read<UserCubit>().getUser(userId);
  }

  // إضافة دالة لتحديث البيانات
  Future<void> refreshData() async {
    final userId = await SharedPreferencesHelper.getString(AppConstants.userId);
    if (!mounted || userId == null || userId.isEmpty) return;
    await context.read<UserCubit>().refreshUserData(userId);
  }

  // دالة للتحقق من انتهاء الاشتراك
  bool _isSubscriptionExpired(DateTime? endDate, int? remindDays) {
    if (endDate == null) {
      return (remindDays ?? 0) <= 0;
    }

    final now = DateTime.now();
    if (now.isAfter(endDate)) {
      return true;
    }

    // Never treat null remindDays as expired while endDate is still valid.
    return remindDays != null && remindDays <= 0 && now.isAfter(endDate);
  }

  // دالة لعرض شاشة انتهاء الاشتراك
  void _showSubscriptionExpiredScreen(String? userEmail, String? endDate) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => SubscriptionExpiredScreen(
          userEmail: userEmail,
          endDate: endDate, // تمرير String مباشرة
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    DateFormat('EEEE d MMM', context.locale.languageCode)
        .format(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(120.h),
        child: const CustomAppBar(
          showNotification: true,
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async => refreshData(), // استخدام دالة التحديث
        child: BlocListener<UserCubit, UserState>(
          listener: (context, state) {
            state.maybeMap(
              success: (userState) async {
                final userData = userState.userData; // TraineeModel

                // Skip subscription expiry check if released/in-review
                if (AppConstants.isReleasedValue) {
                  return;
                }

                // التحقق من انتهاء الاشتراك
                DateTime? endDate = userData.endPackage; // مباشرة DateTime?
                String? endDateString;

                // تحويل DateTime إلى String للتمرير للشاشة
                if (endDate != null) {
                  endDateString = endDate.toIso8601String();
                }

                if (_isSubscriptionExpired(endDate, userData.remindDays)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _showSubscriptionExpiredScreen(
                      userData.email,
                      endDateString, // تمرير String
                    );
                  });
                }
              },
              orElse: () {},
            );
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const MemberShipCard(),
                SizedBox(height: 10.h),
                const BannerCarouselSlider(),
                Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 2.h),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16.r),
                    onTap: () =>
                        Navigator.pushNamed(context, Routes.athleticRecord),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F766E), Color(0xFF115E59)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F766E)
                                .withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(10.r),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.emoji_events_rounded,
                              color: Colors.amber,
                              size: 22.sp,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  safeTr(
                                    'homeUser.athleticRecordTitle',
                                    fallback: 'السجل الرياضي الذكي 🏆',
                                    context: context,
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  safeTr(
                                    'homeUser.athleticRecordSub',
                                    fallback:
                                        'تطوّر أوزانك • أرقامك القياسية • قياسات الجسم والاستشفاء',
                                    context: context,
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11.sp,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: Colors.amber,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16.r),
                    onTap: () => Navigator.pushNamed(context, Routes.foodScanner),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF102E50), Color(0xFF1E4068)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16.r),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF102E50).withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(10.r),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.amber,
                              size: 22.sp,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  safeTr(
                                    'homeUser.foodScannerTitle',
                                    fallback: 'حاسبة السعرات بالكاميرا 📸',
                                    context: context,
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  safeTr(
                                    'homeUser.foodScannerSub',
                                    fallback:
                                        'صوّر وجبتك واعرف السعرات والبروتين والكارب فوراً',
                                    context: context,
                                  ),
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11.sp,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: Colors.amber,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AiAnyFeatureGate(
                  traineeOnly: true,
                  builder: (ctx) => Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 20.w, vertical: 6.h),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16.r),
                      onTap: () {
                        final uid =
                            AiFeatureFlagsService.instance.currentUserId ?? '';
                        Navigator.pushNamed(
                          ctx,
                          Routes.aiAssistantHub,
                          arguments: {
                            'userId': uid,
                            'coachId': 'admin',
                            'isCoach': false,
                          },
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14.w,
                          vertical: 12.h,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1D4ED8), Color(0xFF1E40AF)],
                          ),
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: Colors.white,
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Text(
                                'المساعد التدريبي وملخص الأسبوع',
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 13.5.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.white70,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const FilesList(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
