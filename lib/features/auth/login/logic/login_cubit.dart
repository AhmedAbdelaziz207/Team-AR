import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/cupertino.dart';
import 'package:team_ar/core/network/api_result.dart';
import 'package:team_ar/core/network/dio_factory.dart';
import 'package:team_ar/core/network/session_auto_refresh_service.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/auth/login/model/login_request_body.dart';
import 'package:team_ar/features/auth/login/repos/login_repository.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';
import '../model/login_response.dart';
import 'login_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/services/background_task_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/notification/services/push_notifications_services.dart';
import 'package:team_ar/features/chat/services/supabase_chat_service.dart';

class LoginCubit extends Cubit<LoginState> {
  LoginCubit(this._loginRepo) : super(const LoginState.loginInitial());
  final LoginRepository _loginRepo;
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  GlobalKey<FormState> formKey = GlobalKey<FormState>();
  LoginRequestBody? _lastRequest;
  bool _prewarmed = false;

  /// Silently warms up DNS, TLS, and IIS AppPool while the user enters
  /// credentials so the first Login tap does not absorb cold-start latency.
  Future<void> prewarmServer() async {
    if (_prewarmed || isClosed || !getIt.isRegistered<ApiService>()) return;
    _prewarmed = true;
    try {
      await getIt<ApiService>().isReleased().timeout(const Duration(seconds: 8));
    } catch (_) {
      // Silent warm-up only.
    }
  }

  /// Retries the most recent login attempt after a transient network timeout.
  void retryLastLogin() {
    if (isClosed || state is LoginLoading || _lastRequest == null) return;
    emitLoginStates(_lastRequest!);
  }

  void emitLoginStates(LoginRequestBody loginRequestBody) async {
    _lastRequest = loginRequestBody;
    emit(const LoginState.loginLoading());

    final ApiResult result = await _loginRepo.login(loginRequestBody);
    if (isClosed) return;
    result.when(
      success: (data) async {
        final loginResponse = data as LoginResponse;
        if (loginResponse.token != null) {
          DioFactory.setTokenIntoHeaderAfterLogin(loginResponse.token!);
        }

        log("User token: ${loginResponse.token}, Role: ${loginResponse.role}");

        final roleStr = loginResponse.role?.toLowerCase().trim() ?? '';
        final bool isTrainerRole = roleStr == 'trainer';
        final bool isAdminRole =
            roleStr == 'admin' || roleStr == 'adimn' || roleStr == 'administrator';

        // -------------------------------------------------------------
        // CASE 1: TRAINER
        // Trainers are staff/coaches. They have NO package subscriptions.
        // They NEVER expire.
        // -------------------------------------------------------------
        if (isTrainerRole) {
          final bool isIncomplete = (loginResponse.isDataCompleted == false);
          await saveUserData(loginResponse, isRealAdmin: false);
          await SessionAutoRefreshService.saveCredentials(
            email: loginRequestBody.email,
            password: loginRequestBody.password,
          );
          if (isClosed) return;
          if (isIncomplete) {
            emit(LoginState.navigateToCompleteData(loginResponse));
          } else {
            emit(LoginState.loginSuccess(loginResponse));
          }
          return;
        }

        // -------------------------------------------------------------
        // CASE 2: ADMIN
        // Admins are system administrators. They NEVER expire and never pay for trainee packages.
        // New trainees are created via registerUser (role="Trainee"), so any admin-role
        // user here is the real admin.
        // -------------------------------------------------------------
        if (isAdminRole) {
          await saveUserData(loginResponse, isRealAdmin: true);
          await SessionAutoRefreshService.saveCredentials(
            email: loginRequestBody.email,
            password: loginRequestBody.password,
          );
          if (isClosed) return;
          emit(LoginState.loginSuccess(loginResponse));
          return;
        }

        // -------------------------------------------------------------
        // CASE 3: TRAINEE (either role="Trainee" or self-registered admin role)
        // -------------------------------------------------------------
        bool isUnpaid = (loginResponse.isPaid == false);
        TraineeModel? fetchedUser;
        final userId = loginResponse.id;

        if (!isUnpaid && userId != null && userId.isNotEmpty) {
          try {
            final api = getIt<ApiService>();
            fetchedUser = await api.getLoggedUserData(userId);
            await TraineesRepository(api).saveLoggedUserCache(
              userId,
              fetchedUser,
            );
            if (isClosed) return;

            final end = fetchedUser.endPackage;
            final hasNoDays = fetchedUser.remindDays != null &&
                fetchedUser.remindDays! <= 0;

            if (end == null) {
              isUnpaid = true;
            } else if (end.isBefore(DateTime.now()) && hasNoDays) {
              log("User package expired -> navigate to subscription expired");
              emit(LoginState.navigateToSubscriptionExpired(loginResponse));
              return;
            } else if (end.isBefore(DateTime.now())) {
              log("User package end date passed -> navigate to subscription expired");
              emit(LoginState.navigateToSubscriptionExpired(loginResponse));
              return;
            }
          } catch (e) {
            // Do not falsely lock out a paid trainee on transient network/server errors.
            log("Failed to verify user package details during login: $e");
          }
        }

        // If user hasn't paid: let UI redirect to plans/payment (do NOT save session yet)
        if (isUnpaid) {
          log("User is not paid -> UI will navigate to plans");
          if (isClosed) return;
          emit(LoginState.loginSuccess(loginResponse));
          return;
        }

        // Valid paid trainee: Save session, credentials, and navigate to home
        await saveUserData(loginResponse, isRealAdmin: false);
        await SessionAutoRefreshService.saveCredentials(
          email: loginRequestBody.email,
          password: loginRequestBody.password,
        );
        if (isClosed) return;
        emit(LoginState.loginSuccess(loginResponse));
      },
      failure: (apiErrorModel) {
        if (!isClosed) emit(LoginState.loginFailure(apiErrorModel));
      },
    );
  }

  Future<void> saveUserData(LoginResponse loginResponse,
      {bool isRealAdmin = false}) async {
    if (loginResponse.token != null && loginResponse.token!.isNotEmpty) {
      await SharedPreferencesHelper.setString(
        AppConstants.token,
        loginResponse.token!,
      );
      DioFactory.setTokenIntoHeaderAfterLogin(loginResponse.token!);
    }
    String? idToSave = loginResponse.id;
    if ((idToSave == null || idToSave.isEmpty) && loginResponse.token != null) {
      try {
        final parts = loginResponse.token!.split('.');
        if (parts.length == 3) {
          final payload = base64Url.normalize(parts[1]);
          final decoded = utf8.decode(base64Url.decode(payload));
          final Map<String, dynamic> data = jsonDecode(decoded);
          idToSave = (data['nameid'] ??
              data['sub'] ??
              data['http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier'] ??
              data['UserId'] ??
              data['id'])?.toString();
        }
      } catch (e) {
        log("JWT userId extract error in LoginCubit: $e");
      }
    }

    if (idToSave != null && idToSave.isNotEmpty) {
      await SharedPreferencesHelper.setString(
        AppConstants.userId,
        idToSave,
      );
      AiFeatureFlagsService.instance.setCurrentUserId(idToSave);
      unawaited(
        AiFeatureFlagsService.instance.refreshIfNeeded(
          force: true,
          userId: idToSave,
        ),
      );
    } else {
      await AiFeatureFlagsService.instance.resetOnLogout();
    }
    await SharedPreferencesHelper.setData(
      'is_real_admin',
      isRealAdmin,
    );

    // Save normalized role string
    String roleToSave;
    if (isRealAdmin) {
      roleToSave = 'Admin';
    } else if (loginResponse.role?.toLowerCase().trim() == 'trainer') {
      roleToSave = 'Trainer';
    } else {
      roleToSave = 'Trainee';
    }

    await SharedPreferencesHelper.setString(
      AppConstants.userRole,
      roleToSave,
    );

    // persist dataCompleted flag safely without crashing on null
    final bool dataCompleted =
        isRealAdmin ? true : (loginResponse.isDataCompleted ?? false);
    await SharedPreferencesHelper.setData(
      AppConstants.dataCompleted,
      dataCompleted,
    );

    // If the logged-in user is a Trainee, fetch and save the trainer's info
    // so navigation_click.dart can open the correct chat without hardcoding.
    final isTrainee =
        !isRealAdmin && loginResponse.role?.toLowerCase() != 'trainer';
    if (isTrainee && loginResponse.id != null) {
      try {
        final supabaseChat = SupabaseChatService();
        final trainerId = await supabaseChat.getTrainerIdForTrainee(loginResponse.id!);
        
        if (trainerId != null && trainerId.isNotEmpty) {
          await SharedPreferencesHelper.setString(AppConstants.trainerId, trainerId);
          await SharedPreferencesHelper.setString(
            AppConstants.trainerName,
            safeTr('common.coach', fallback: 'المدرب'),
          );
          await SharedPreferencesHelper.setString(AppConstants.trainerEmail, '');
          log('Trainer info saved from Supabase: id=$trainerId');
        } else {
          // Fallback to REST API if no Supabase history
          final api = getIt<ApiService>();
          final contacts = await api.getAllChas();
          if (contacts.isNotEmpty) {
            final trainer = contacts.first;
            if (trainer.id != null) {
              await SharedPreferencesHelper.setString(AppConstants.trainerId, trainer.id!);
              await SharedPreferencesHelper.setString(
                AppConstants.trainerName,
                trainer.userName ?? safeTr('common.coach', fallback: 'المدرب'),
              );
              await SharedPreferencesHelper.setString(AppConstants.trainerEmail, trainer.email ?? '');
              log('Trainer info saved from REST API: id=${trainer.id}, name=${trainer.userName}');
            }
          }
        }
      } catch (e) {
        log('Could not fetch trainer info during login: $e');
      }
    }

    if (isRealAdmin) {
      BackgroundTaskService.initialize(
        'https://exiovcdrkakpwpvuplzb.supabase.co',
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImV4aW92Y2Rya2FrcHdwdnVwbHpiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODcwNzY4NjMsImV4cCI6MjEwMjY1Mjg2M30.faEeC_8uh4CaxFJ50Ua8Et9OJtqcR57RB9Z6WZAxb3g',
      );
    } else {
      BackgroundTaskService.cancel();
    }

    // Register FCM device token and subscribe to user topics on login
    FirebaseNotificationsServices.sendFcmTokenToServer();
  }


  /// Check data completion status on app startup
  void checkDataCompletionOnStartup() async {
    final token = await SharedPreferencesHelper.getString(AppConstants.token);
    final userRole =
        await SharedPreferencesHelper.getString(AppConstants.userRole);
    final dataCompleted =
        await SharedPreferencesHelper.getBool(AppConstants.dataCompleted);
    final userId = await SharedPreferencesHelper.getString(AppConstants.userId);

    if (token != null &&
        userRole?.toLowerCase() == 'trainer'.toLowerCase() &&
        !dataCompleted) {
      // Create a mock LoginResponse for navigation
      final mockLoginResponse = LoginResponse(
        token: token,
        role: userRole,
        id: userId,
        isDataCompleted: dataCompleted,
      );
      emit(LoginState.navigateToCompleteData(mockLoginResponse));
    }
  }
}
