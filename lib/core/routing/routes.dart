class Routes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const userHome = '/home';
  static const rootScreen = '/root';
  static const selectLanguage = '/selectLanguage';
  static const plans = '/plans';
  static const exercise = '/exercise';
  static const confirmSubscription = '/confirm-subscription';
  static const adminHome = '/adminHome';
  static const adminLanding = '/adminLanding';
  static const adminTraineesScreen = '/subscribedUsersScreen';
  static const managePlansScreen = '/managePlansScreen';
  static const manageMealsScreen = '/manageMealsScreen';
  static const editPlan = '/editPlan';
  static const mealDetails = '/mealDetails';
  static const addMeal = '/addMeal';
  static const selectUserMeals = '/addUserMeals';

  static const userInfo = '/userInfo';

  static const usersAboutToExpire = '/usersAboutToExpire';

  static const registerSuccess = '/registerSuccess';

  static const addWorkout = '/addWorkout';

  static const changePassword = '/changePassword';

  static const adminUserMeals = '/adminUserMeals';

  static const chat = '/chat';

  static const notification = '/notification';

  static const String subscriptionExpired = '/subscriptionExpired';
  static const String subscriptionPlans = '/subscriptionPlans';

  // Admin: Add new user
  static const String adminAddUser = '/adminAddUser';

  // Complete user data after login
  static const String completeData = '/completeData';

  // Trainees follow-up (+14 days)
  static const String followUpTrainees = '/followUpTrainees';

  // Coach View: Trainee Progress (Workouts & Meals)
  static const String traineeProgress = '/traineeProgress';

  // V2 Core Routes
  static const String workoutOverview = '/workoutOverview';
  static const String workoutFocusMode = '/workoutFocusMode';
  static const String singleExerciseDetail = '/singleExerciseDetail';
  static const String dietDashboard = '/dietDashboard';
  static const String workoutBuilder = '/workoutBuilder';
  static const String coachMonitoring = '/coachMonitoring';
  static const String traineeMasterProfile = '/traineeMasterProfile';
  static const String foodScanner = '/foodScanner';
  static const String athleticRecord = '/athleticRecord';
  // Pre-baked AI Assistant routes (unreachable while remote flags are OFF)
  static const String aiAssistantHub = '/aiAssistantHub';
  static const String aiFaqManager = '/aiFaqManager';
  static const String aiCoachDnaAndTriage = '/aiCoachDnaAndTriage';
}
