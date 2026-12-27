import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/add_workout/model/add_workout_params.dart';
import 'package:team_ar/features/auth/login/ui/login_screen.dart';
import 'package:team_ar/features/auth/register/logic/admin_register_cubit.dart';
import 'package:team_ar/features/auth/register/ui/admin_register_screen.dart';
import 'package:team_ar/features/chat/logic/chat_cubit.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/chat/ui/message_screen.dart';
import 'package:team_ar/features/confirm_subscription/confirm_subscription_screen.dart';
import 'package:team_ar/features/confirm_subscription/logic/confirm_subscription_cubit.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/logic/trainees_cubit.dart';
import 'package:team_ar/features/home/user/logic/user_cubit.dart';
import 'package:team_ar/features/landing/admin/admin_landing_screen.dart';
import 'package:team_ar/features/manage_meals_screen/logic/meal_cubit.dart';
import 'package:team_ar/features/manage_meals_screen/model/meal_model.dart';
import 'package:team_ar/features/manage_meals_screen/ui/add_meal_screen.dart';
import 'package:team_ar/features/manage_meals_screen/ui/manage_food_screen.dart';
import 'package:team_ar/features/manage_plans/ui/manage_plans_screen.dart';
import 'package:team_ar/features/notification/screens/notification_screen.dart';
import 'package:team_ar/features/onboarding/onboarding_screen.dart';
import 'package:team_ar/features/plans_screen/logic/user_plans_cubit.dart';
import 'package:team_ar/features/plans_screen/model/user_plan.dart';
import 'package:team_ar/features/plans_screen/plans_screen.dart';
import 'package:team_ar/features/profile_screen/change_password_screen.dart';
import 'package:team_ar/features/select_launguage/select_launguage.dart';
import 'package:team_ar/features/select_meals/model/select_meal_params.dart';
import 'package:team_ar/features/select_meals/select_meals_screen.dart';
import 'package:team_ar/features/splash/splash_screen.dart';
import 'package:team_ar/features/subscription/screens/subscription_expired_screen.dart';
import 'package:team_ar/features/trainees_screen/trainees_screen.dart';
import 'package:team_ar/features/trainer_register_success/trainer_register_success_screen.dart';
import 'package:team_ar/features/update_user_diet/admin_users_meal_screen.dart';
import 'package:team_ar/features/users_management/ui/users_about_to_expire_screen.dart';
import 'package:team_ar/features/work_out/logic/workout_cubit.dart';
import 'package:team_ar/features/workout_systems/logic/workout_system_cubit.dart';
import '../../features/auth/login/logic/login_cubit.dart';
import '../../features/diet/logic/user_diet_cubit.dart';
import '../../features/diet/ui/user_meal_details.dart';
import '../../features/home/admin/admin_home_screen.dart';
import '../../features/home/admin/repos/trainees_repository.dart';
import '../../features/home/user/logic/navigation/navigation_cubit.dart';
import '../../features/home/user/logic/navigation/nav_bar_items.dart';
import '../../features/home/user/ui/root_screen.dart';
import '../../features/notification/logic/notification_cubit.dart';
import '../../features/trainer_register_success/model/register_success_model.dart';
import '../../features/user_info/trainee_info_screen.dart';
import '../../features/work_out/ui/exercise_screen.dart';
import 'package:team_ar/features/complete_data/logic/complete_data_cubit.dart';
import 'package:team_ar/features/complete_data/ui/complete_data_screen.dart';
import 'package:team_ar/features/follow_up/logic/follow_up_cubit.dart';
import 'package:team_ar/features/follow_up/ui/follow_up_trainees_screen.dart';
import 'package:team_ar/features/athletic_record/logic/athletic_record_cubit.dart';
import 'package:team_ar/features/athletic_record/ui/athletic_record_screen.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';
import 'package:team_ar/features/workout_v2/models/exercise_model.dart';
import 'package:team_ar/features/workout_v2/ui/workout_overview_screen.dart';
import 'package:team_ar/features/workout_v2/ui/single_exercise_detail_screen.dart';
import 'package:team_ar/features/workout_v2/ui/workout_focus_mode_screen.dart';
import 'package:team_ar/features/diet_v2/ui/diet_dashboard_screen.dart';
import 'package:team_ar/features/coach_v2/ui/workout_builder_screen.dart';
import 'package:team_ar/features/coach_v2/ui/coach_monitoring_screen.dart';
import 'package:team_ar/features/coach_v2/ui/trainee_master_profile_screen.dart';
import 'package:team_ar/features/food_scanner/logic/food_scanner_cubit.dart';
import 'package:team_ar/features/food_scanner/ui/food_scanner_screen.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_faq_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_fusion_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/screens/ai_assistant_hub_screen.dart';
import 'package:team_ar/features/ai_assistant/presentation/screens/ai_coach_dna_and_triage_screen.dart';
import 'package:team_ar/features/ai_assistant/presentation/screens/ai_faq_manager_screen.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_fusion_service.dart';

class AppRouter {
  static Route<dynamic>? onGenerateRoute(RouteSettings? settings) {
    switch (settings?.name) {
      case Routes.splash:
        return MaterialPageRoute(
          builder: (context) => const SplashScreen(),
        );
      case Routes.onboarding:
        return MaterialPageRoute(
          builder: (context) => const OnboardingScreen(),
        );
      case Routes.selectLanguage:
        return MaterialPageRoute(
          builder: (context) => const SelectLanguage(),
        );
      case Routes.login:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<LoginCubit>(),
            child: const LoginScreen(),
          ),
        );

      case Routes.register:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => UserPlansCubit(),
            child: const PlansScreen(isAdminFlow: false),
          ),
        );

      case Routes.plans:
        final isAdminFlow = settings?.arguments is Map &&
            (settings!.arguments as Map)['isAdminFlow'] == true;
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => UserPlansCubit(),
            child: PlansScreen(isAdminFlow: isAdminFlow),
          ),
        );

      case Routes.confirmSubscription:
        late final UserPlan plan;
        bool isAdminFlow = false;
        if (settings?.arguments is Map) {
          final args = settings!.arguments as Map;
          plan = args['plan'] as UserPlan;
          isAdminFlow = args['isAdminFlow'] == true;
        } else {
          plan = settings?.arguments as UserPlan;
        }

        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<ConfirmSubscriptionCubit>()
              ..configure(plan: plan, isAdminFlow: isAdminFlow),
            child: ConfirmSubscriptionScreen(
              userPlan: plan,
              isAdminFlow: isAdminFlow,
            ),
          ),
        );

      case Routes.adminLanding:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<TraineeCubit>(),
            child: const AdminLandingScreen(),
          ),
        );

      case Routes.adminHome:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<TraineeCubit>(),
            child: const AdminHomeScreen(),
          ),
        );
      case Routes.managePlansScreen:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => UserPlansCubit(),
            child: const ManagePlansScreen(),
          ),
        );
      case Routes.manageMealsScreen:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => MealCubit(),
            child: const ManageMealsScreen(),
          ),
        );
      case Routes.adminTraineesScreen:
        final rawArgs = settings?.arguments;
        final List<TraineeModel> trainees = rawArgs is List<TraineeModel>
            ? rawArgs
            : (rawArgs is List
                ? rawArgs.whereType<TraineeModel>().toList()
                : const <TraineeModel>[]);

        return MaterialPageRoute(
          builder: (context) => MultiBlocProvider(
            providers: [
              BlocProvider(create: (context) => UserCubit()),
              BlocProvider(
                create: (context) =>
                    TraineeCubit(getIt<TraineesRepository>()),
              ),
            ],
            child: TraineesScreen(trainees: trainees),
          ),
        );

      case Routes.rootScreen:
        final int? initialIndex =
            settings?.arguments is int ? (settings!.arguments as int) : null;
        final navCubit = getIt<NavigationCubit>();
        if (initialIndex != null &&
            initialIndex >= 0 &&
            initialIndex < NavBarItems.values.length) {
          navCubit.getNavBarItem(NavBarItems.values[initialIndex]);
        }
        return MaterialPageRoute(
          builder: (context) => MultiBlocProvider(
            providers: [
              BlocProvider.value(
                value: navCubit,
              ),
              BlocProvider(
                create: (context) => UserCubit(),
              ),
            ],
            child: const RootScreen(),
          ),
        );

      case Routes.exercise:
        return MaterialPageRoute(
            builder: (context) => BlocProvider(
                  create: (context) => getIt<WorkoutCubit>(),
                  child: const ExerciseScreen(),
                ));
      case Routes.addMeal:
        return MaterialPageRoute(
            builder: (context) => BlocProvider(
                  create: (context) => MealCubit(),
                  child: const AddMealScreen(),
                ));
      case Routes.userInfo:
        final trainee = settings?.arguments as TraineeModel;

        return MaterialPageRoute(
            builder: (context) => MultiBlocProvider(
                  providers: [
                    BlocProvider(
                      create: (context) => UserCubit(),
                    ),
                    BlocProvider(
                      create: (context) => UserPlansCubit(),
                    ),
                  ],
                  child: TraineeInfoScreen(
                    traineeModel: trainee,
                  ),
                ));
      case Routes.selectUserMeals:
        final params = settings?.arguments as SelectMealParams;
        return MaterialPageRoute(
            builder: (context) => BlocProvider(
                  create: (context) => MealCubit(),
                  child: SelectMealsScreen(params: params),
                ));
      case Routes.mealDetails:
        final meal = settings?.arguments as DietMealModel;
        return MaterialPageRoute(
          builder: (context) => UserMealDetails(meal: meal),
        );
      case Routes.usersAboutToExpire:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => TraineeCubit(getIt<TraineesRepository>()),
            child: const UsersAboutToExpireScreen(),
          ),
        );
      case Routes.registerSuccess:
        final data = settings?.arguments as RegisterSuccessModel;
        return MaterialPageRoute(
          builder: (context) => TrainerRegistrationSuccess(
            data: data,
          ),
        );
      case Routes.addWorkout:
        final dynamic rawArgs = settings?.arguments;
        String? traineeId;
        if (rawArgs is AddWorkoutParams) {
          traineeId = rawArgs.traineeId;
        } else if (rawArgs is String) {
          traineeId = rawArgs;
        }
        return MaterialPageRoute(
          builder: (context) =>
              WorkoutBuilderScreen(targetTraineeId: traineeId),
        );
      case Routes.changePassword:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => WorkoutSystemCubit(),
            child: ChangePasswordScreen(),
          ),
        );
      case Routes.completeData:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => CompleteDataCubit(),
            child: const CompleteDataScreen(),
          ),
        );
      case Routes.adminUserMeals:
        final userId = settings?.arguments as String;
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => UserDietCubit(),
            child: AdminMealsScreen(
              userId: userId,
            ),
          ),
        );

      case Routes.subscriptionExpired:
        return MaterialPageRoute(
          builder: (context) => const SubscriptionExpiredScreen(),
        );
      case Routes.chat:
        final user = settings?.arguments as ChatUserModel;

        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => ChatCubit(),
            child: MessagesScreen(
              receiver: user,
            ),
          ),
        );
      case Routes.notification:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<NotificationCubit>(),
            child: const NotificationScreen(),
          ),
        );

      case Routes.adminAddUser:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<AdminRegisterCubit>(),
            child: const AdminRegisterScreen(),
          ),
        );

      case Routes.followUpTrainees:
        final targetTraineeId = settings?.arguments as String?;
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<FollowUpCubit>(),
            child: FollowUpTraineesScreen(
              targetTraineeId: targetTraineeId,
            ),
          ),
        );

      case Routes.traineeProgress:
        final trainee = settings?.arguments as TraineeModel?;
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<AthleticRecordCubit>(),
            child: AthleticRecordScreen(trainee: trainee, isCoachView: true),
          ),
        );

      case Routes.athleticRecord:
        final trainee = settings?.arguments as TraineeModel?;
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<AthleticRecordCubit>(),
            child: AthleticRecordScreen(trainee: trainee, isCoachView: false),
          ),
        );

      case Routes.workoutOverview:
        final workoutId = settings?.arguments as String?;
        return MaterialPageRoute(
          builder: (context) =>
              WorkoutOverviewScreen(initialWorkoutId: workoutId),
        );

      case Routes.singleExerciseDetail:
        final exercise = settings?.arguments as ExerciseModel;
        return MaterialPageRoute(
          builder: (context) => SingleExerciseDetailScreen(exercise: exercise),
        );

      case Routes.workoutFocusMode:
        final workout = settings?.arguments as WorkoutModel;
        return MaterialPageRoute(
          builder: (context) => WorkoutFocusModeScreen(workout: workout),
        );

      case Routes.dietDashboard:
        final userId = settings?.arguments as String?;
        return MaterialPageRoute(
          builder: (context) => DietDashboardScreen(userId: userId),
        );

      case Routes.workoutBuilder:
        String? traineeId;
        int? initialMode;
        if (settings?.arguments is String) {
          traineeId = settings?.arguments as String;
        } else if (settings?.arguments is int) {
          initialMode = settings?.arguments as int;
        } else if (settings?.arguments is Map<String, dynamic>) {
          final map = settings!.arguments as Map<String, dynamic>;
          traineeId = map['traineeId'] as String?;
          initialMode = map['initialMode'] as int?;
        }
        return MaterialPageRoute(
          builder: (context) => WorkoutBuilderScreen(
            targetTraineeId: traineeId,
            initialMode: initialMode,
          ),
        );

      case Routes.coachMonitoring:
        final args = settings?.arguments as Map<String, dynamic>?;
        final traineeId = args?['traineeId'] as String? ?? 'trainee_default';
        final traineeName = args?['traineeName'] as String? ??
            safeTr('common.trainee', fallback: 'المتدرب');
        return MaterialPageRoute(
          builder: (context) => CoachMonitoringScreen(
            traineeId: traineeId,
            traineeName: traineeName,
          ),
        );

      case Routes.traineeMasterProfile:
        final trainee = settings?.arguments as TraineeModel;
        return MaterialPageRoute(
          builder: (context) => TraineeMasterProfileScreen(trainee: trainee),
        );

      case Routes.foodScanner:
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (context) => getIt<FoodScannerCubit>(),
            child: const FoodScannerScreen(),
          ),
        );

      case Routes.aiAssistantHub:
        final args = settings?.arguments is Map
            ? Map<String, Object?>.from(settings!.arguments as Map)
            : const <String, Object?>{};
        final fallbackUserId =
            AiFeatureFlagsService.instance.currentUserId ?? '';
        final userId = args['userId']?.toString() ?? fallbackUserId;
        final coachId = args['coachId']?.toString() ?? userId;
        final isCoach = args['isCoach'] == true;
        final rawTrainees = args['trainees'];
        final trainees = rawTrainees is List
            ? rawTrainees
                .whereType<Map>()
                .map((m) => m.map((k, v) => MapEntry('$k', '${v ?? ''}')))
                .toList()
            : const <Map<String, String>>[];
        final rawStats = args['coachStats'];
        final coachStats = rawStats is Map
            ? Map<String, Object?>.from(rawStats)
            : const <String, Object?>{};
        return MaterialPageRoute(
          builder: (context) => AiAssistantHubScreen(
            userId: userId,
            coachId: coachId,
            isCoach: isCoach,
            focusTraineeId: args['focusTraineeId']?.toString() ??
                args['targetId']?.toString(),
            focusTraineeName: args['focusTraineeName']?.toString(),
            trainees: trainees,
            coachStats: coachStats,
          ),
        );

      case Routes.aiFaqManager:
        final args = settings?.arguments is Map
            ? Map<String, Object?>.from(settings!.arguments as Map)
            : const <String, Object?>{};
        final coachId = args['coachId']?.toString() ??
            AiFeatureFlagsService.instance.currentUserId ??
            '';
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (_) => AiFaqCubit(getIt<AiAssistantRepository>()),
            child: AiFaqManagerScreen(coachId: coachId),
          ),
        );

      case Routes.aiCoachDnaAndTriage:
        final args = settings?.arguments is Map
            ? Map<String, Object?>.from(settings!.arguments as Map)
            : const <String, Object?>{};
        final coachId = args['coachId']?.toString() ??
            AiFeatureFlagsService.instance.currentUserId ??
            '';
        final rawTrainees = args['trainees'];
        final trainees = rawTrainees is List
            ? rawTrainees
                .whereType<Map>()
                .map((m) => m.map((k, v) => MapEntry('$k', '${v ?? ''}')))
                .toList()
            : const <Map<String, String>>[];
        return MaterialPageRoute(
          builder: (context) => BlocProvider(
            create: (_) => AiFusionCubit(getIt<AiFusionService>()),
            child: AiCoachDnaAndTriageScreen(
              coachId: coachId,
              trainees: trainees,
            ),
          ),
        );

      default:
        return MaterialPageRoute(
          builder: (context) {
            Navigator.of(context);
            return const Scaffold();
          },
        );
    }
  }
}
