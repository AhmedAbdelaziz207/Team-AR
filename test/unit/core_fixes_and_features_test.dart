import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/network/network_interceptors.dart';
import 'package:team_ar/core/network/session_auto_refresh_service.dart';
import 'package:team_ar/core/network/session_expiry_handler.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/features/chat/model/chat_model.dart';
import 'package:team_ar/features/chat/services/chat_storage.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_result.dart';
import 'package:team_ar/features/workout_v2/widgets/universal_inline_video_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SessionAutoRefreshService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('encrypts, reads, and clears credentials cleanly', () async {
      await SessionAutoRefreshService.saveCredentials(
        email: 'member@teamar.app',
        password: 'StrongPassword123!',
      );

      final prefs = await SharedPreferences.getInstance();
      final rawCipher = prefs.getString('session_vault_credentials_v1');
      expect(rawCipher, isNotNull);
      expect(rawCipher, isNot(contains('StrongPassword123!')));

      final creds = await SessionAutoRefreshService.readCredentials();
      expect(creds, isNotNull);
      expect(creds!.email, equals('member@teamar.app'));
      expect(creds.password, equals('StrongPassword123!'));

      await SessionAutoRefreshService.clearCredentials();
      expect(await SessionAutoRefreshService.readCredentials(), isNull);
    });

    test('refreshSession stores fresh token on 200 and flags invalidCredentials on 401',
        () async {
      await SessionAutoRefreshService.saveCredentials(
        email: 'member@teamar.app',
        password: 'pw',
      );

      final okDio = Dio();
      okDio.httpClientAdapter = _FakeAdapter((options) async {
        return ResponseBody.fromString(
          jsonEncode({'token': 'new_jwt_token_abc', 'id': 'user_99'}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final okResult = await SessionAutoRefreshService.refreshSession(
        clientOverride: okDio,
      );
      expect(okResult.token, equals('new_jwt_token_abc'));
      expect(okResult.invalidCredentials, isFalse);
      expect(okResult.networkError, isFalse);
      expect(
        await SharedPreferencesHelper.getString(AppConstants.token),
        equals('new_jwt_token_abc'),
      );

      final badDio = Dio();
      badDio.httpClientAdapter = _FakeAdapter((options) async {
        return ResponseBody.fromString('Unauthorized', 401);
      });

      final badResult = await SessionAutoRefreshService.refreshSession(
        clientOverride: badDio,
      );
      expect(badResult.token, isNull);
      expect(badResult.invalidCredentials, isTrue);
    });
  });

  group('Network Interceptors Resilience', () {
    test(
        'AuthSessionInterceptor refreshes token on 401, retries, and skips logout',
        () async {
      SharedPreferences.setMockInitialValues({});
      int unauthorizedCalls = 0;
      int refreshCalls = 0;
      int requestCount = 0;

      SessionExpiryHandler.onUnauthorizedOverride = () async {
        unauthorizedCalls++;
      };
      addTearDown(() {
        SessionExpiryHandler.onUnauthorizedOverride = null;
      });

      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        requestCount++;
        if (requestCount == 1) {
          return ResponseBody.fromString('', 401);
        }
        expect(
          options.headers['Authorization'],
          equals('Bearer refreshed_token_xyz'),
        );
        return ResponseBody.fromString(
          '{"ok":true}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      dio.interceptors.add(
        AuthSessionInterceptor(
          clearInMemoryToken: () {},
          dio: dio,
          onRefreshSession: () async {
            refreshCalls++;
            return (
              token: 'refreshed_token_xyz',
              invalidCredentials: false,
              networkError: false,
            );
          },
        ),
      );

      final res = await dio.get<dynamic>('api/Account/GetUserById');
      expect(res.statusCode, equals(200));
      expect(refreshCalls, equals(1));
      expect(requestCount, equals(2));
      expect(unauthorizedCalls, equals(0));
    });

    test(
        'AuthSessionInterceptor does NOT log out user when refresh encounters networkError',
        () async {
      SharedPreferences.setMockInitialValues({});
      int unauthorizedCalls = 0;

      SessionExpiryHandler.onUnauthorizedOverride = () async {
        unauthorizedCalls++;
      };
      addTearDown(() {
        SessionExpiryHandler.onUnauthorizedOverride = null;
      });

      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      dio.httpClientAdapter = _FakeAdapter(
        (_) async => ResponseBody.fromString('', 401),
      );

      dio.interceptors.add(
        AuthSessionInterceptor(
          clearInMemoryToken: () {},
          dio: dio,
          onRefreshSession: () async => (
            token: null,
            invalidCredentials: false,
            networkError: true,
          ),
        ),
      );

      await expectLater(
        () => dio.get<dynamic>('api/Account/GetUserById'),
        throwsA(isA<DioException>()),
      );

      expect(unauthorizedCalls, equals(0));
    });

    test('TransientRetryInterceptor retries idempotent GET on HTTP 500',
        () async {
      final dio =
          Dio(BaseOptions(baseUrl: 'https://ahmedramadangym.premiumasp.net/'));
      int attempts = 0;

      dio.httpClientAdapter = _FakeAdapter((options) async {
        attempts++;
        if (attempts == 1) {
          return ResponseBody.fromString('Internal Server Error', 500);
        }
        return ResponseBody.fromString(
          '[]',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      dio.interceptors.add(
        TransientRetryInterceptor(
          dio,
          maxRetries: 2,
          baseDelay: const Duration(milliseconds: 5),
        ),
      );

      final res = await dio.get<dynamic>('api/UserFood/GetFoodsForUser');
      expect(attempts, equals(2));
      expect(res.statusCode, equals(200));
    });
  });

  group('Admin Workout Library Persistence', () {
    test('SharedPreferencesHelper.removeAll preserves workout template library keys',
        () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.token: 'jwt_token',
        AppConstants.userId: 'admin_1',
        AppConstants.userRole: 'Admin',
        'coach_custom_workout_templates_v2': '[{"id":"t1","title":"Push"}]',
        'coach_hidden_templates_v2': '["default_push_day"]',
        'coach_pending_template_sync_v2': '["t1"]',
      });

      await SharedPreferencesHelper.removeAll();
      final prefs = await SharedPreferences.getInstance();

      expect(prefs.getString(AppConstants.token), isNull);
      expect(prefs.getString(AppConstants.userId), isNull);
      expect(prefs.getString(AppConstants.userRole), isNull);
      expect(
        prefs.getString('coach_custom_workout_templates_v2'),
        equals('[{"id":"t1","title":"Push"}]'),
      );
      expect(
        prefs.getString('coach_hidden_templates_v2'),
        equals('["default_push_day"]'),
      );
      expect(
        prefs.getString('coach_pending_template_sync_v2'),
        equals('["t1"]'),
      );
    });
  });

  group('VideoUrlHelper.extractYoutubeId', () {
    test('extracts 11-char YouTube ID from all common YouTube URL formats', () {
      const expected = 'dQw4w9WgXcQ';
      const urls = [
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        'https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=42s',
        'https://youtu.be/dQw4w9WgXcQ?si=abc123',
        'https://www.youtube.com/shorts/dQw4w9WgXcQ?feature=share',
        'https://www.youtube.com/embed/dQw4w9WgXcQ',
        'https://www.youtube.com/live/dQw4w9WgXcQ?feature=shared',
      ];

      for (final url in urls) {
        expect(
          VideoUrlHelper.extractYoutubeId(url),
          equals(expected),
          reason: 'Failed on $url',
        );
      }
    });
  });

  group('ChatStorage chronological ordering', () {
    test('saves and loads messages oldest->newest and handles null timestamps',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = ChatStorage();

      await storage.saveMessages('peer_1', [
        ChatMessageModel(
          senderId: 'u1',
          message: 'newest',
          timestamp: '2026-10-10T12:05:00Z',
        ),
        ChatMessageModel(
          senderId: 'u2',
          message: 'null_time',
          timestamp: null,
        ),
        ChatMessageModel(
          senderId: 'u1',
          message: 'oldest',
          timestamp: '2026-10-10T12:00:00Z',
        ),
      ]);

      final loaded = await storage.getMessages('peer_1');
      expect(loaded.length, equals(3));
      expect(loaded[0].message, equals('null_time'));
      expect(loaded[1].message, equals('oldest'));
      expect(loaded[2].message, equals('newest'));
    });
  });

  group('FoodScanResult serialization & portion scaling', () {
    test('round-trips JSON and scales nutrition values accurately', () {
      final raw = {
        'id': 'scan_1',
        'is_food': true,
        'meal_name_ar': 'صدر دجاج مشوي وأرز',
        'meal_name_en': 'Grilled Chicken & Rice',
        'estimated_weight_grams': 350,
        'total_calories': 520,
        'protein_g': 46,
        'carbs_g': 54,
        'fats_g': 10,
        'fiber_g': 3,
        'sugar_g': 2,
        'health_score': 9,
        'coach_tip_ar': 'وجبة ممتازة بعد التمرين.',
        'scanned_at': '2026-10-10T14:00:00.000Z',
        'items': [
          {
            'name_ar': 'صدر دجاج',
            'name_en': 'Chicken breast',
            'estimated_grams': 180,
            'calories': 300,
            'protein_g': 42,
            'carbs_g': 0,
            'fats_g': 6,
          },
        ],
      };

      final parsed = FoodScanResult.fromJson(raw);
      expect(parsed.totalCalories, equals(520.0));
      expect(parsed.items.length, equals(1));

      final encoded = parsed.toJson();
      final reparsed = FoodScanResult.fromJson(encoded);
      expect(reparsed.mealNameAr, equals('صدر دجاج مشوي وأرز'));
      expect(reparsed.healthScore, equals(9));

      final scaled = parsed.scaled(1.5);
      expect(scaled.totalCalories, equals(780.0));
      expect(scaled.proteinG, equals(69.0));
      expect(scaled.carbsG, equals(81.0));
      expect(scaled.fatsG, equals(15.0));
      expect(scaled.estimatedWeightGrams, equals(525.0));
      expect(scaled.items.first.calories, equals(450.0));
    });
  });
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}
