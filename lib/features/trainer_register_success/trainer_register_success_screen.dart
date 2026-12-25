import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/app_local_keys.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/trainer_register_success/model/register_success_model.dart';
import 'package:url_launcher/url_launcher.dart';

class TrainerRegistrationSuccess extends StatelessWidget {
  const TrainerRegistrationSuccess({super.key, this.data});

  final RegisterSuccessModel? data;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const AppBarBackButton(),
      ),
      body: Center(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title and check icon
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "بيانات حساب المتدرب الجديد",
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: "Cairo",
                    ),
                  ),
                  Icon(
                    Icons.check_circle,
                    color: AppColors.green,
                    size: 26.sp,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${data?.userName ?? ""} (${AppLocalKeys.newUser.tr()})',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: AppColors.primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // Username section
              _InfoField(
                label: AppLocalKeys.email.tr(),
                value: data?.email ?? "",
              ),
              const SizedBox(height: 16),

              // Password section
              _InfoField(
                label: AppLocalKeys.password.tr(),
                value: data?.password ?? "",
              ),
              SizedBox(height: 24.h),

              // Share to WhatsApp button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: data != null
                      ? () {
                          shareToWhatsApp(context, data!);
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    AppLocalKeys.shareToWhatsApp.tr(),
                    style: TextStyle(
                      fontSize: 16.sp,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              // Back to dashboard button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () async {
                    final token = await SharedPreferencesHelper.getString(
                      AppConstants.token,
                    );
                    final role = await SharedPreferencesHelper.getString(
                      AppConstants.userRole,
                    );
                    final isRealAdmin =
                        await SharedPreferencesHelper.getBool('is_real_admin');
                    final normRole = role?.toLowerCase().trim() ?? '';
                    final hasActiveAdminSession = token != null &&
                        token.trim().isNotEmpty &&
                        !JwtHelper.isTokenExpired(token) &&
                        (isRealAdmin ||
                            normRole == 'admin' ||
                            normRole == 'adimn' ||
                            normRole == 'administrator');

                    if (!context.mounted) return;
                    Navigator.of(context).pushNamedAndRemoveUntil(
                      hasActiveAdminSession ? Routes.adminLanding : Routes.login,
                      (route) => false,
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primaryColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    'العودة للرئيسية',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: AppColors.primaryColor,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoField extends StatelessWidget {
  final String label;
  final String value;

  const _InfoField({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label (${AppLocalKeys.readOnly.tr()})',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.primaryColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, color: AppColors.primaryColor),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: value));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppLocalKeys.copiedToClipboard.tr()),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> shareToWhatsApp(BuildContext context, RegisterSuccessModel data) async {
  final message = '''
🎉 مرحباً بك في تطبيق Team AR!

بيانات تسجيل الدخول الخاصة بك:
👤 اسم المستخدم: ${data.userName}
🧾 البريد الإلكتروني: ${data.email}
🔑 كلمة المرور: ${data.password}

يرجى تسجيل الدخول إلى التطبيق لإكمال بياناتك والبدء في برنامجك التدريبي.
''';

  final url = Uri.parse("https://wa.me/?text=${Uri.encodeComponent(message)}");

  try {
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(url);
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح تطبيق واتساب، يرجى نسخ البيانات')),
      );
    }
  }
}
