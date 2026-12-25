import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/plans_screen/model/user_plan.dart';

import '../../auth/register/model/user_model.dart';
import '../../auth/register/model/register_admin_request.dart';
import '../../auth/register/repos/register_repository.dart';
import '../../chat/services/coach_ai_copilot_service.dart';
import '../../chat/services/supabase_chat_service.dart';
import '../../payment/model/pending_registration_data.dart';
import 'confirm_subscription_state.dart';

class ConfirmSubscriptionCubit extends Cubit<ConfirmSubscriptionState> {
  ConfirmSubscriptionCubit() : super(const ConfirmSubscriptionState.initial());

  final RegisterRepository repo = RegisterRepository(getIt<ApiService>());
  GlobalKey<FormState> formKey = GlobalKey<FormState>();
  bool isSendImages = false;
  late UserPlan userPlan;
  final now = DateTime.now();
  bool isAdmin = false;

  /// Allows admin-initiated account creation ONLY when explicitly entered from
  /// the admin flow AND backed by an active non-expired admin JWT session.
  @visibleForTesting
  static bool evaluateAdminCreationAllowed({
    required bool isAdminFlow,
    required String? token,
    required String? role,
    required bool isRealAdmin,
  }) {
    if (!isAdminFlow) return false;
    if (token == null || token.trim().isEmpty) return false;
    if (JwtHelper.isTokenExpired(token)) return false;
    final normRole = role?.toLowerCase().trim() ?? '';
    return isRealAdmin ||
        normRole == 'admin' ||
        normRole == 'adimn' ||
        normRole == 'administrator';
  }

  void configure({
    required UserPlan plan,
    required bool isAdminFlow,
  }) {
    userPlan = plan;
    final prefs = getIt<SharedPreferences>();
    final token = prefs.getString(AppConstants.token);
    final role = prefs.getString(AppConstants.userRole);
    final isRealAdmin = prefs.getBool('is_real_admin') ?? false;
    isAdmin = evaluateAdminCreationAllowed(
      isAdminFlow: isAdminFlow,
      token: token,
      role: role,
      isRealAdmin: isRealAdmin,
    );
  }

  final nameController = TextEditingController();
  final ageController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final heightController = TextEditingController();
  final weightController = TextEditingController();
  final trainingDaysController = TextEditingController();
  final smokingController = TextEditingController();
  final lastTrainedController = TextEditingController();
  final painController = TextEditingController();
  final allergyController = TextEditingController();
  final infectionController = TextEditingController();
  final genderController = TextEditingController();

  // final abilityMoneyController = TextEditingController();
  final aimOfJoinController = TextEditingController();
  final dailyWorkController = TextEditingController();
  final foodSystemController = TextEditingController();
  final numberOfMealsController = TextEditingController();

  UserModel getUser() {
    log("User Plan: ${userPlan.duration}");
    log("end date: ${now.add(Duration(days: userPlan.duration!))}");



    return UserModel(
      id: 0,
      // Keep as default or update based on logic
      userName: nameController.text.trim(),
      age: int.tryParse(ageController.text) ?? 0,
      address: addressController.text,
      phone: phoneController.text,
      email: emailController.text,
      password: passwordController.text,
      long: int.tryParse(heightController.text) ?? 0,
      weight: int.tryParse(weightController.text) ?? 0,
      dailyWork: dailyWorkController.text,
      areYouSmoker: smokingController.text,
      aimOfJoin: aimOfJoinController.text,
      anyPains: painController.text,
      allergyOfFood: allergyController.text,
      foodSystem: foodSystemController.text,
      numberOfMeals: int.tryParse(numberOfMealsController.text) ?? 0,
      // Replace with user input if needed
      lastExercise: lastTrainedController.text,
      anyInfection: infectionController.text,
      abilityOfSystemMoney: "NA",

      // Replace with user input if needed
      numberOfDays: int.tryParse(trainingDaysController.text) ?? 0,
      gender: genderController.text,

    startPackage: now,
    endPackage: now.add(Duration(days: userPlan.duration!)),

    packageId: userPlan.id, // Replace with user input if needed
    );
  }

  String _generateValidUserName(String name, String email) {
    const arabicToLatin = {
      'ا': 'a', 'أ': 'a', 'إ': 'a', 'آ': 'a', 'ء': 'a',
      'ب': 'b', 'ت': 't', 'ث': 'th', 'ج': 'g', 'ح': 'h',
      'خ': 'kh', 'د': 'd', 'ذ': 'z', 'ر': 'r', 'ز': 'z',
      'س': 's', 'ش': 'sh', 'ص': 's', 'ض': 'd', 'ط': 't',
      'ظ': 'z', 'ع': 'a', 'غ': 'gh', 'ف': 'f', 'ق': 'k',
      'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n', 'ه': 'h',
      'و': 'w', 'ي': 'y', 'ى': 'a', 'ة': 'a', 'ئ': 'y', 'ؤ': 'o'
    };

    final buffer = StringBuffer();
    for (int i = 0; i < name.length; i++) {
      final char = name[i];
      if (arabicToLatin.containsKey(char)) {
        buffer.write(arabicToLatin[char]);
      } else if (RegExp(r'[a-zA-Z0-9]').hasMatch(char)) {
        buffer.write(char);
      }
    }

    final candidate = buffer.toString().trim();
    if (candidate.length >= 3) {
      return candidate[0].toUpperCase() + candidate.substring(1);
    }

    final emailPrefix = email.split('@').first.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    if (emailPrefix.length >= 3) {
      return emailPrefix[0].toUpperCase() + emailPrefix.substring(1);
    }

    return "User${DateTime.now().millisecondsSinceEpoch % 1000000}";
  }

  /// Packages form details without creating a server account until payment succeeds.
  PendingRegistrationData buildPendingRegistration() {
    final start = DateTime.now();
    final durationDays = userPlan.duration ?? 30;
    final end = start.add(Duration(days: durationDays));
    final rawName = nameController.text.trim();
    final rawEmail = emailController.text.trim();
    final validUserName = _generateValidUserName(rawName, rawEmail);

    return PendingRegistrationData(
      userName: validUserName,
      displayName: rawName.isNotEmpty ? rawName : validUserName,
      email: rawEmail,
      password: passwordController.text,
      plan: userPlan,
      startPackage: start,
      endPackage: end,
    );
  }

  void subscribe() async {
    if (!isAdmin) {
      log('Blocked direct subscribe() for non-admin: payment required first.');
      return;
    }
    emit(const ConfirmSubscriptionState.loading());
    log("Subscribe new user by Admin");
    final start = now;
    final end = now.add(Duration(days: userPlan.duration!));

    final rawName = nameController.text.trim();
    final rawEmail = emailController.text.trim();
    final validUserName = _generateValidUserName(rawName, rawEmail);

    final req = RegisterAdminRequest(
      userName: validUserName,
      email: rawEmail,
      password: passwordController.text,
      startPackage: start,
      endPackage: end,
      packageId: userPlan.id!,
    );

    // Register user as Trainee (never Admin)
    final result = await repo.registerUser(req);
    result.when(
      success: (data) async {
        // Activate trainee payment silently in the background
        if (data.id != null && data.id!.isNotEmpty) {
          try {
            await repo.updateUserPayment(data.id!);
          } catch (_) {}

          // Send personalized human-voice welcome message in the coach's learned style
          try {
            final adminId =
                getIt<SharedPreferences>().getString(AppConstants.userId);
            final aiWelcomeEnabled = AiFeatureFlagsService.instance.isEnabled(
              AiFeatureFlag.suggestReply,
              userId: adminId,
            );
            if (aiWelcomeEnabled && adminId != null && adminId.isNotEmpty) {
              final client = SupabaseChatService();
              final copilot = CoachAiCopilotService();
              final welcomeMsg = await copilot.generateWelcomeMessage(
                coachId: adminId,
                traineeId: data.id!,
                traineeProfile: CoachAiCopilotService.traineeProfilePayload(
                  name: rawName.isNotEmpty ? rawName : validUserName,
                  weightKg: num.tryParse(weightController.text.trim()),
                  heightCm: int.tryParse(heightController.text.trim()),
                  age: int.tryParse(ageController.text.trim()),
                  trainingDays: int.tryParse(trainingDaysController.text.trim()),
                  painOrInjury: painController.text.trim(),
                  allergy: allergyController.text.trim(),
                ),
              );
              if (welcomeMsg != null && welcomeMsg.isNotEmpty) {
                await client.sendMessage(
                  adminId,
                  data.id!,
                  welcomeMsg,
                );

                await getIt<ApiService>().sendMessage({
                  'receiverId': data.id,
                  'message': welcomeMsg,
                });
              }
            }
          } catch (e) {
            log("Failed to send automated welcome message: $e");
          }
        }
        emit(ConfirmSubscriptionState.success(data));
      },
      failure: (error) => emit(ConfirmSubscriptionState.failure(error)),
    );
  }

  @override
  Future<void> close() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    ageController.dispose();
    phoneController.dispose();
    addressController.dispose();
    heightController.dispose();
    weightController.dispose();
    trainingDaysController.dispose();
    smokingController.dispose();
    lastTrainedController.dispose();
    painController.dispose();
    allergyController.dispose();
    infectionController.dispose();
    genderController.dispose();
    return super.close();
  }
  
  updateUserPayment(String userId) async {
  log("Update user payment");
    emit(const ConfirmSubscriptionState.loading());
    await repo.updateUserPayment(userId);
  }
}
