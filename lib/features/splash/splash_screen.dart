import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/network/dio_factory.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/network/session_auto_refresh_service.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';
import '../../core/services/subscription_service.dart';
import '../subscription/screens/subscription_expired_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(
      const Duration(seconds: 2),
      () async {
        await _fetchAndSaveReleaseStatus();
        if (mounted) {
          await handleNavigation();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.newPrimaryColor,
        ),
      ),
    );
  }

  Future<void> handleNavigation() async {
    String? token = await SharedPreferencesHelper.getString(AppConstants.token);
    if (token != null && token.isNotEmpty && JwtHelper.isTokenExpired(token)) {
      final refresh = await SessionAutoRefreshService.refreshSession().timeout(
        const Duration(seconds: 8),
        onTimeout: () => (
          token: null,
          invalidCredentials: false,
          networkError: true,
        ),
      );
      if (refresh.token != null && refresh.token!.isNotEmpty) {
        token = refresh.token;
      } else if (refresh.invalidCredentials) {
        await SessionAutoRefreshService.clearCredentials();
        await SharedPreferencesHelper.removeAll();
        DioFactory.clearTokenHeader();
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.login,
          (route) => false,
        );
        return;
      }
      // On networkError, proceed using local session and cached data.
    }

    final userRole =
        await SharedPreferencesHelper.getString(AppConstants.userRole);
    final userId = await SharedPreferencesHelper.getString(AppConstants.userId);
    final isDataCompleted =
        await SharedPreferencesHelper.getBool(AppConstants.dataCompleted);

    log("HandleNavigation: dataCompleted, $isDataCompleted");

    if (token != null && token.isNotEmpty && userRole != null && mounted) {
      final role = userRole.toLowerCase().trim();
      final isRealAdmin =
          await SharedPreferencesHelper.getBool('is_real_admin');
      if (!mounted) return;
      if ((role == 'admin' || role == 'adimn' || role == 'administrator') &&
          isRealAdmin) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.adminLanding,
          (route) => false,
        );
        return;
      } else {
        // Non-admin: if trainer, do not check subscription (trainers are not subscribers)
        if (userRole.toLowerCase() == 'trainer'.toLowerCase()) {
          if (isDataCompleted == false) {
            Navigator.pushNamedAndRemoveUntil(
              context,
              Routes.completeData,
              (route) => false,
            );
            return;
          } else {
            Navigator.pushNamedAndRemoveUntil(
              context,
              Routes.rootScreen,
              (route) => false,
            );
            return;
          }
        } else {
          // For non-trainer users, proceed with subscription check
          await _checkUserSubscription(userId);
        }
      }
    } else {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.onboarding,
          (route) => false,
        );
      }
    }
  }

  Future<void> _checkUserSubscription(String? userId) async {
    final isReleased =
        await SharedPreferencesHelper.getBool(AppConstants.isReleased);
    AppConstants.isReleasedValue = isReleased;
    if (!mounted) return;

    if (userId == null || userId.isEmpty) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        Routes.onboarding,
        (route) => false,
      );
      return;
    }

    try {
      final repo = TraineesRepository(getIt<ApiService>());
      final result = await repo.getLoggedUser(userId);
      if (!mounted) return;

      result.when(
        success: (trainerData) async {
          // تحويل TrainerModel إلى نوع يمكن للـ SubscriptionService التعامل معه
          final status =
              await SubscriptionService.checkTrainerModelSubscription(
                  trainerData);
          if (!mounted) return;

          if (status == SubscriptionStatus.expired) {
            // الاشتراك منتهي - إظهار شاشة انتهاء الاشتراك
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => const SubscriptionExpiredScreen(),
              ),
              (route) => false,
            );
          } else {
            // الاشتراك نشط أو قارب على الانتهاء - الانتقال للشاشة الرئيسية
            Navigator.pushNamedAndRemoveUntil(
              context,
              Routes.rootScreen,
              (route) => false,
            );
          }
        },
        failure: (error) async {
          if (error.statusCode == 401) {
            final refresh =
                await SessionAutoRefreshService.refreshSession().timeout(
              const Duration(seconds: 8),
              onTimeout: () => (
                token: null,
                invalidCredentials: false,
                networkError: true,
              ),
            );
            if (!mounted) return;

            if (refresh.token != null && refresh.token!.isNotEmpty) {
              final retryResult = await repo.getLoggedUser(userId);
              if (!mounted) return;
              final handled = retryResult.when(
                success: (trainerData) => trainerData,
                failure: (_) => null,
              );
              if (handled != null) {
                final status =
                    await SubscriptionService.checkTrainerModelSubscription(
                        handled);
                if (!mounted) return;
                if (status == SubscriptionStatus.expired) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SubscriptionExpiredScreen(),
                    ),
                    (route) => false,
                  );
                } else {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    Routes.rootScreen,
                    (route) => false,
                  );
                }
                return;
              }
            }

            if (refresh.networkError && !refresh.invalidCredentials) {
              Navigator.pushNamedAndRemoveUntil(
                context,
                Routes.rootScreen,
                (route) => false,
              );
              return;
            }
          }

          // فقط نظف البيانات واخرج إذا كان الخطأ يدل على مشكلة حقيقية في الحساب (مثل 401، 403، 404)
          // وإلا فهو مجرد خطأ في الاتصال بالشبكة أو الخادم (مثل Timeout)، ونريد أن نمرر المستخدم
          // إلى الشاشة الرئيسية حتى يتمكن من تصفح بياناته المخزنة محلياً.
          final isAuthError = error.statusCode == 401 ||
              error.statusCode == 403 ||
              error.statusCode == 404 ||
              (error.message?.toLowerCase().contains('unauthorized') ?? false);

          if (isAuthError) {
            await SessionAutoRefreshService.clearCredentials();
            await SharedPreferencesHelper.removeAll();
            DioFactory.clearTokenHeader();
            if (!mounted) return;
            Navigator.pushNamedAndRemoveUntil(
              context,
              Routes.login,
              (route) => false,
            );
          } else {
            // خطأ في الشبكة أو السيرفر، انتقل للشاشة الرئيسية واستخدم الكاش
            if (!mounted) return;
            Navigator.pushNamedAndRemoveUntil(
              context,
              Routes.rootScreen,
              (route) => false,
            );
          }
        },
      );
    } catch (e) {
      // في حالة وجود خطأ استثنائي، نمرر المستخدم للشاشة الرئيسية للاعتماد على الكاش بدلاً من مسح بياناته
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          Routes.rootScreen,
          (route) => false,
        );
      }
    }
  }

  Future<void> _fetchAndSaveReleaseStatus() async {
    try {
      final api = getIt<ApiService>();
      final released =
          await api.isReleased().timeout(const Duration(seconds: 6));
      await SharedPreferencesHelper.setData(AppConstants.isReleased, released);
      AppConstants.isReleasedValue = released;
      log('isReleased from API: $released');
    } catch (e) {
      // في حالة فشل الـ API، نعتمد false (الوضع الطبيعي)
      await SharedPreferencesHelper.setData(AppConstants.isReleased, false);
      AppConstants.isReleasedValue = false;
      log('فشل جلب isReleased، الافتراضي = false: $e');
    }
  }
}
