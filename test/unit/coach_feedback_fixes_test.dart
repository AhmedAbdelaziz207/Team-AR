import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/features/chat/logic/chat_cubit.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/chat/services/chat_storage.dart';
import 'package:team_ar/features/chat/services/supabase_chat_service.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/workout_v2/models/exercise_model.dart';
import 'package:team_ar/features/workout_v2/models/workout_model.dart';
import 'package:team_ar/features/workout_v2/services/workout_day_progress_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WorkoutDayProgressStore day transition', () {
    final workouts = [
      WorkoutModel(
        id: 'w_day1',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Push',
        dayOfWeek: 'اليوم الأول',
        createdAt: DateTime(2026, 12, 1),
        exercises: const [
          ExerciseModel(id: 'ex_1', workoutId: 'w_day1', name: 'Bench Press'),
        ],
      ),
      WorkoutModel(
        id: 'w_day2',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Pull',
        dayOfWeek: 'اليوم الثاني',
        createdAt: DateTime(2026, 12, 2),
        exercises: const [
          ExerciseModel(id: 'ex_2', workoutId: 'w_day2', name: 'Lat Pulldown'),
        ],
      ),
      WorkoutModel(
        id: 'w_day3',
        coachId: 'c1',
        traineeId: 't1',
        title: 'Legs',
        dayOfWeek: 'اليوم الثالث',
        createdAt: DateTime(2026, 12, 3),
        exercises: const [
          ExerciseModel(id: 'ex_3', workoutId: 'w_day3', name: 'Squat'),
        ],
      ),
    ];

    test('advances immediately from Day 1 to Day 2 on explicit finish', () {
      expect(
        WorkoutDayProgressStore.resolveNextDayIndex(workouts: workouts),
        equals(0),
      );

      // Finished Day 1 locally (even with 0 cloud sets logged) -> opens Day 2.
      expect(
        WorkoutDayProgressStore.resolveNextDayIndex(
          workouts: workouts,
          lastFinishedWorkoutId: 'w_day1',
          lastFinishedAt: DateTime.utc(2026, 12, 9, 10, 0),
        ),
        equals(1),
      );

      // Wraps from last day (Day 3) back to Day 1.
      expect(
        WorkoutDayProgressStore.resolveNextDayIndex(
          workouts: workouts,
          lastFinishedWorkoutId: 'w_day3',
          lastFinishedAt: DateTime.utc(2026, 12, 9, 12, 0),
        ),
        equals(0),
      );

      // Picks newer cloud completion over older local marker.
      expect(
        WorkoutDayProgressStore.resolveNextDayIndex(
          workouts: workouts,
          lastFinishedWorkoutId: 'w_day1',
          lastFinishedAt: DateTime.utc(2026, 12, 9, 10, 0),
          lastCloudExerciseId: 'ex_2',
          lastCloudLogAt: DateTime.utc(2026, 12, 9, 14, 0),
        ),
        equals(2),
      );
    });

    test('persists and reads finished day marker in SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({});
      await WorkoutDayProgressStore.markDayFinished(
        traineeId: 't_99',
        workoutId: 'w_day1',
        finishedAt: DateTime.utc(2026, 12, 9, 15, 0),
      );
      final saved = await WorkoutDayProgressStore.getLastFinished('t_99');
      expect(saved, isNotNull);
      expect(saved!.workoutId, equals('w_day1'));
    });
  });

  group('Chat permanent unread clearing via read watermarks', () {
    test(
        'keeps unread badge at 0 after reading even with stale Supabase/legacy counts, and lights up on newer message',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = ChatStorage();
      final readAt = DateTime.utc(2026, 12, 9, 18, 0, 0);
      await storage.markPeerReadAt('coach_1', 'trainee_1', readAt);

      final watermarks = await storage.getReadWatermarks('coach_1');
      expect(watermarks['trainee_1'], equals(readAt));

      final staleContacts = [
        ChatUserModel(
          id: 'trainee_1',
          userName: 'أحمد',
          numOfUnReadMessages: 3, // Stale ASP.NET badge
          lastMessageDateTime: '2026-12-09T17:55:00Z',
        ),
      ];

      // Scenario A: Even if cloud summary still reports unreadCount=2 at <= readAt
      final Map<String, ChatSummaryInfo> staleSummary = {
        'trainee_1': (
          lastMessage: 'رسالة قديمة مقروءة',
          lastTimestamp: '2026-12-09T17:59:00Z',
          unreadCount: 2,
        ),
      };
      final afterRead = ChatCubit.enrichContactsWithSummaries(
        staleContacts,
        staleSummary,
        readWatermarks: watermarks,
      );
      expect(afterRead.first.numOfUnReadMessages, equals(0));

      // Scenario B: Brand-new incoming message arrives AFTER readAt -> lights up!
      final Map<String, ChatSummaryInfo> newIncomingSummary = {
        'trainee_1': (
          lastMessage: 'رسالة جديدة يا كابتن',
          lastTimestamp: '2026-12-09T18:05:00Z',
          unreadCount: 1,
        ),
      };
      final onNewMessage = ChatCubit.enrichContactsWithSummaries(
        staleContacts,
        newIncomingSummary,
        readWatermarks: watermarks,
      );
      expect(onNewMessage.first.numOfUnReadMessages, equals(1));
    });
  });

  group('Food Scanner approximate weight ranges', () {
    test('formats approximate range for plates and exact weight for labels',
        () {
      expect(formatApproxWeightRangeAr(95), equals('من 90 إلى 100 جم'));
      expect(formatApproxWeightRangeAr(350), equals('من 325 إلى 375 جم'));
      expect(formatApproxWeightRangeAr(14), equals('من 12 إلى 16 جم'));
      expect(
        formatApproxWeightRangeAr(100, exactLabel: true),
        equals('100 جم'),
      );

      final plateScan = FoodScanResult(
        id: 's1',
        isFood: true,
        scanMode: ScanMode.plate,
        mealNameAr: 'كشري مصري',
        mealNameEn: 'Koshari',
        estimatedWeightGrams: 95,
        totalCalories: 165,
        proteinG: 5,
        carbsG: 31,
        fatsG: 3,
        fiberG: 3,
        sugarG: 1,
        healthScore: 6,
        coachTipAr: 'وجبة غنية بالكارب.',
        items: const [
          ScannedFoodItem(
            nameAr: 'عدس وأرز ومكرونة',
            nameEn: 'Lentils rice pasta',
            estimatedGrams: 95,
            calories: 165,
            proteinG: 5,
            carbsG: 31,
            fatsG: 3,
          ),
        ],
        scannedAt: DateTime(2026, 12, 9),
      );
      expect(plateScan.approxWeightRangeAr, equals('من 90 إلى 100 جم'));
      expect(
        plateScan.items.first.approxWeightRangeAr,
        equals('من 90 إلى 100 جم'),
      );
    });
  });
}
