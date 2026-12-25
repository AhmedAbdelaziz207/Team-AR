import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_local_keys.dart';

import 'package:team_ar/core/network/dio_factory.dart';
import 'package:team_ar/core/network/session_auto_refresh_service.dart';
import 'package:team_ar/core/services/background_task_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/chat/services/chat_presence_service.dart';
import 'package:team_ar/features/coach_v2/services/workout_template_service.dart';
import 'package:team_ar/features/notification/services/push_notifications_services.dart';

class LogoutButton extends StatefulWidget {
  const LogoutButton({super.key});

  @override
  State<LogoutButton> createState() => _LogoutButtonState();
}

class _LogoutButtonState extends State<LogoutButton> {
  bool isPressed = false;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.newPrimaryColor,
      ),
      onPressed: isPressed
          ? null
          : () {
              setState(() {
                isPressed = true;
              });
              logout(context);
            },
      child: isPressed
          ? const CircularProgressIndicator(
              color: AppColors.newPrimaryColor,
            )
          : Text(
              AppLocalKeys.logout.tr(),
              style: const TextStyle(
                  color: AppColors.white, fontWeight: FontWeight.bold),
            ),
    );
  }

  void logout(BuildContext context) async {
    try {
      await WorkoutTemplateService.syncPendingTemplates().timeout(
        const Duration(seconds: 4),
      );
    } catch (_) {}
    BackgroundTaskService.cancel();
    await ChatPresenceService.instance.goOfflineAndDisconnect();
    await FirebaseNotificationsServices.unSubscribeOnLogout();
    await SessionAutoRefreshService.clearCredentials();
    DioFactory.clearTokenHeader();
    await AiFeatureFlagsService.instance.resetOnLogout();
    await SharedPreferencesHelper.removeAll();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        Routes.login,
        (route) => false,
      );
    }
  }
}
