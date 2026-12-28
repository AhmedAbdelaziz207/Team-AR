import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/payment/logic/payment_cubit.dart';
import 'package:team_ar/features/payment/repository/payment_repository.dart';
import 'package:team_ar/features/payment/service/fawaterk_service.dart';
import 'package:team_ar/features/payment/service/payment_security_service.dart';
import '../../features/auth/login/logic/login_cubit.dart';
import '../../features/auth/login/repos/login_repository.dart';
import '../../features/auth/register/logic/register_cubit.dart';
import '../../features/auth/register/logic/admin_register_cubit.dart';
import '../../features/auth/register/repos/register_repository.dart';
import '../../features/confirm_subscription/logic/confirm_subscription_cubit.dart';
import '../../features/home/admin/logic/trainees_cubit.dart';
import '../../features/home/admin/repos/trainees_repository.dart';
import '../../features/home/user/logic/navigation/navigation_cubit.dart';
import '../../features/notification/logic/notification_cubit.dart';
import '../../features/notification/services/local_notification_service.dart';
import '../../features/notification/services/notification_repo_impl.dart';
import '../../features/notification/services/notification_repository.dart';
import '../../features/notification/services/notification_storage.dart';
import '../../features/work_out/logic/workout_cubit.dart';
import '../../features/workout_log/logic/workout_log_cubit.dart';
import '../../features/workout_log/repos/workout_log_repository.dart';
import '../../features/diet/repos/meal_log_repository.dart';
import '../../features/diet/repos/user_diet_repository.dart';
import '../../features/diet/services/meal_reminder_service.dart';
import '../../features/diet/logic/meal_confirmation_cubit.dart';
import '../../features/follow_up/services/follow_up_service.dart';
import '../../features/follow_up/logic/follow_up_cubit.dart';
import '../network/api_service.dart';
import '../network/dio_factory.dart';
import '../network/signalr_service.dart';
import '../services/notification_service.dart';
import '../../features/workout_v2/repos/workout_repository_v2.dart';
import '../../features/diet_v2/repos/diet_repository_v2.dart';
import '../../features/workout_v2/logic/workout_overview_cubit.dart';
import '../../features/diet_v2/logic/diet_dashboard_cubit.dart';
import '../../features/food_scanner/logic/food_scanner_cubit.dart';
import '../../features/food_scanner/repos/food_scanner_repository.dart';
import '../../features/food_scanner/services/hydration_sync_service.dart';
import '../../features/food_scanner/services/trainee_diet_context_loader.dart';
import '../../features/athletic_record/logic/athletic_record_cubit.dart';
import '../../features/athletic_record/repos/athletic_record_repository.dart';
import '../../features/workout_systems/repo/workout_system_repository.dart';
import '../../features/ai_assistant/data/datasources/ai_gateway_client.dart';
import '../../features/ai_assistant/data/repositories/ai_assistant_repository_impl.dart';
import '../../features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import '../../features/ai_assistant/services/ai_feature_flags_service.dart';
import '../../features/ai_assistant/services/ai_fusion_service.dart';

final getIt = GetIt.instance;

Future<void> setupServiceLocator() async {
  try {
    // Shared Preferences
    final sharedPreferences = await SharedPreferences.getInstance();
    getIt.registerSingleton<SharedPreferences>(sharedPreferences);

    // Dio and ApiService
    Dio dio = await DioFactory.getDio();
    getIt.registerLazySingleton<Dio>(() => dio);
    getIt.registerLazySingleton<ApiService>(() => ApiService(getIt<Dio>()));
    print('✅ ApiService registered successfully');

    // إضافة خدمة فواتيرك
    getIt.registerLazySingleton<FawaterkService>(() => FawaterkService());

    // إضافة مستودع الدفع
    getIt.registerLazySingleton<PaymentRepository>(
      () => PaymentRepository(getIt<FawaterkService>(), getIt<ApiService>()),
    );


    // // في ملف dependency_injection.dart
    // void setupPaymentDependencies() {
    //   // تسجيل خدمة فواتيرك
    //   getIt.registerLazySingleton<FawaterkService>(
    //         () => FawaterkService(),
    //   );
    //
    //   // تسجيل مستودع الدفع
    //   getIt.registerLazySingleton<PaymentRepository>(
    //         () => PaymentRepository(
    //       getIt<FawaterkService>(),
    //       getIt<ApiService>(),
    //     ),
    //   );
    // }











    // // تسجيل خدمات الدفع الإضافية
    // getIt.registerLazySingleton<PaymentHistoryService>(
    //   () => PaymentHistoryService(
    //       getIt<ApiService>(), getIt<SharedPreferences>()),
    // );

    // getIt.registerLazySingleton<PaymentRetryService>(
    //   () => PaymentRetryService(getIt<PaymentRepository>()),
    // );

    getIt.registerLazySingleton<PaymentSecurityService>(
      () => PaymentSecurityService(),
    );

    // تسجيل PaymentCubit
    getIt.registerFactory<PaymentCubit>(
      () => PaymentCubit(getIt<PaymentRepository>()),
    );

    // Notification Repository
    getIt.registerLazySingleton<NotificationRepository>(
      () => NotificationRepositoryImpl(
        getIt<ApiService>(),
        getIt<SharedPreferences>(),
      ),
    );

    // Local Notification Service
    getIt.registerLazySingleton<LocalNotificationService>(
      () => LocalNotificationService(),
    );

    // Notification Service
    getIt.registerLazySingleton<NotificationService>(
      () => NotificationService(
        localNotificationService: getIt<LocalNotificationService>(),
        repository: getIt<NotificationRepository>(),
      ),
    );

    // SignalR Service
    getIt.registerLazySingleton<SignalRService>(
      () => SignalRService(),
    );

    // Login
    getIt.registerLazySingleton<LoginRepository>(
        () => LoginRepository(getIt<ApiService>()));
    getIt.registerFactory<LoginCubit>(
        () => LoginCubit(getIt<LoginRepository>()));

    // Register
    getIt.registerLazySingleton<RegisterRepository>(
        () => RegisterRepository(getIt<ApiService>()));
    getIt.registerFactory<RegisterCubit>(
        () => RegisterCubit(getIt<RegisterRepository>()));

    // Admin Register
    getIt.registerFactory<AdminRegisterCubit>(
        () => AdminRegisterCubit(getIt<RegisterRepository>()));

    // Confirm Subscription
    getIt.registerFactory<ConfirmSubscriptionCubit>(
        () => ConfirmSubscriptionCubit());

    // Admin Home
    getIt.registerLazySingleton<TraineesRepository>(
        () => TraineesRepository(getIt<ApiService>()));
    getIt.registerFactory<TraineeCubit>(
        () => TraineeCubit(getIt<TraineesRepository>()));

    // Follow Up (+14 days tracking)
    getIt.registerLazySingleton<FollowUpService>(() => FollowUpService());
    getIt.registerFactory<FollowUpCubit>(() => FollowUpCubit(
          followUpService: getIt<FollowUpService>(),
          traineesRepository: getIt<TraineesRepository>(),
        ));

    // Navigation
    getIt.registerLazySingleton<NavigationCubit>(() => NavigationCubit());

    // Workout
    getIt.registerLazySingleton<WorkoutSystemRepository>(
        () => WorkoutSystemRepository(getIt<ApiService>()));
    getIt.registerFactory<WorkoutCubit>(() => WorkoutCubit());

    // Workout Log (Weights recording)
    getIt.registerLazySingleton<WorkoutLogRepository>(
        () => WorkoutLogRepository());
    getIt.registerFactory<WorkoutLogCubit>(
        () => WorkoutLogCubit(getIt<WorkoutLogRepository>()));

    // Meal Confirmation & Reminders
    getIt.registerLazySingleton<MealLogRepository>(
        () => MealLogRepository());
    getIt.registerLazySingleton<MealReminderService>(
        () => MealReminderService(getIt<LocalNotificationService>()));
    getIt.registerFactory<MealConfirmationCubit>(() => MealConfirmationCubit(
          getIt<MealLogRepository>(),
          getIt<MealReminderService>(),
        ));

    // Notification Storage
    getIt.registerLazySingleton<NotificationStorage>(
        () => NotificationStorage());

    // Notification Cubit
    getIt.registerFactory<NotificationCubit>(() => NotificationCubit(
          notificationService: getIt<NotificationService>(),
          repository: getIt<NotificationRepository>(),
          localNotificationService: getIt<LocalNotificationService>(),
          storage: getIt<NotificationStorage>(),
        ));

    // V2 Training & Diet Repositories
    getIt.registerLazySingleton<WorkoutRepositoryV2>(
        () => WorkoutRepositoryV2());
    getIt.registerLazySingleton<DietRepositoryV2>(
        () => DietRepositoryV2());

    // V2 Cubits
    getIt.registerLazySingleton<HydrationSyncService>(
        () => HydrationSyncService());
    getIt.registerFactory<WorkoutOverviewCubit>(
        () => WorkoutOverviewCubit(getIt<WorkoutRepositoryV2>()));
    getIt.registerFactory<DietDashboardCubit>(() => DietDashboardCubit(
          getIt<DietRepositoryV2>(),
          hydrationService: getIt<HydrationSyncService>(),
          scannerRepo: getIt<FoodScannerRepository>(),
        ));

    // AI Food & Water Smart Scanner V3
    getIt.registerLazySingleton<UserDietRepository>(
        () => UserDietRepository(getIt<ApiService>()));
    getIt.registerLazySingleton<FoodScannerRepository>(
      () => FoodScannerRepository(
        dietRepoV2: getIt<DietRepositoryV2>(),
        mealLogRepo: getIt<MealLogRepository>(),
      ),
    );
    getIt.registerLazySingleton<TraineeDietContextLoader>(
      () => TraineeDietContextLoader(
        dietRepoV2: getIt<DietRepositoryV2>(),
        userDietRepo: getIt<UserDietRepository>(),
        mealLogRepo: getIt<MealLogRepository>(),
        traineesRepo: getIt<TraineesRepository>(),
        scannerRepo: getIt<FoodScannerRepository>(),
        hydrationService: getIt<HydrationSyncService>(),
      ),
    );
    getIt.registerFactory<FoodScannerCubit>(
      () => FoodScannerCubit(
        getIt<FoodScannerRepository>(),
        getIt<TraineeDietContextLoader>(),
        getIt<HydrationSyncService>(),
      ),
    );

    // Smart Athletic Record (Trainee & Coach)
    getIt.registerLazySingleton<AthleticRecordRepository>(
      () => AthleticRecordRepository(
        getIt<WorkoutRepositoryV2>(),
        getIt<WorkoutLogRepository>(),
        getIt<MealLogRepository>(),
        getIt<FoodScannerRepository>(),
      ),
    );
    getIt.registerFactory<AthleticRecordCubit>(
      () => AthleticRecordCubit(getIt<AthleticRecordRepository>()),
    );

    // Pre-baked AI Assistant (17 features behind fail-closed remote flags)
    getIt.registerLazySingleton<AiGatewayClient>(() => AiGatewayClient());
    getIt.registerLazySingleton<AiAssistantRepository>(
      () => AiAssistantRepositoryImpl(
        getIt<AiGatewayClient>(),
        platform: AiFeatureFlagsService.instance.platformName,
      ),
    );
    AiFeatureFlagsService.instance
        .attachRepository(getIt<AiAssistantRepository>());
    getIt.registerLazySingleton<AiFusionService>(
      () => AiFusionService(
        getIt<AiGatewayClient>(),
        platform: AiFeatureFlagsService.instance.platformName,
      ),
    );

    // Initialize Notification Service
    await getIt<NotificationService>().initialize();
    print('✅ تم تهيئة NotificationService بنجاح');
  } catch (e) {
    print('❌ خطأ في تهيئة الخدمات: ${e.toString()}');
    rethrow;
  }
}

Future<void> disposeServiceLocator() async {
  try {
    getIt<NotificationService>().dispose();
    await getIt.reset();
    print('✅ تم تنظيف الخدمات بنجاح');
  } catch (e) {
    print('❌ خطأ في تنظيف الخدمات: ${e.toString()}');
  }
}

void validateServiceRegistration() {
  final requiredServices = [
    SharedPreferences,
    Dio,
    ApiService,
    NotificationRepository,
    LocalNotificationService,
    NotificationService,
    LoginRepository,
    RegisterRepository,
    TraineesRepository,
  ];

  for (final serviceType in requiredServices) {
    if (!getIt.isRegistered(instance: serviceType)) {
      throw Exception('الخدمة غير مسجلة: ${serviceType.toString()}');
    }
  }

  print('✅ تم تسجيل جميع الخدمات بنجاح');

  // تم نقل تسجيل الخدمات التالية إلى setupServiceLocator()
  // getIt.registerLazySingleton<FawaterkService>(() => FawaterkService());
  // getIt.registerLazySingleton<PaymentRepository>(
  //   () => PaymentRepository(getIt<FawaterkService>(), getIt<ApiService>()),
  // );
}
