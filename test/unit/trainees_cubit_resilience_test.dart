import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/logic/trainees_cubit.dart';
import 'package:team_ar/features/home/admin/logic/trainees_state.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TraineesRepository & TraineeCubit resilience', () {
    test('serves cached new trainees on network failure after prior success',
        () async {
      SharedPreferences.setMockInitialValues({});
      bool shouldFailWithTimeout = false;

      final api = _FakeApiService(
        onGetNewTrainees: () async {
          if (shouldFailWithTimeout) {
            throw DioException(
              requestOptions: RequestOptions(path: 'api/Account/GetNewUsers'),
              type: DioExceptionType.connectionTimeout,
            );
          }
          return [
            TraineeModel(
              id: 'u1',
              userName: 'Mohamed',
              email: 'm@example.com',
              long: 175,
              weight: 75,
              age: 26,
              startPackage: null,
              endPackage: null,
              name: 'VIP',
              duration: 90,
              oldPrice: 1000,
              newPrice: 800,
              gender: 'male',
            ),
          ];
        },
      );

      final repo = TraineesRepository(api);
      final cubit = TraineeCubit(repo);

      await cubit.getNewTrainees(forceRefresh: true);
      expect(cubit.state, isA<TraineeSuccess>());
      expect(cubit.isShowingCachedData, isFalse);

      shouldFailWithTimeout = true;
      await cubit.getNewTrainees(forceRefresh: true);

      expect(cubit.state, isA<TraineeSuccess>());
      expect(cubit.isShowingCachedData, isTrue);
      expect((cubit.state as TraineeSuccess).trainees.single.id, equals('u1'));

      await cubit.close();
    });

    test('never serves offline cache when backend returns 401 Unauthorized',
        () async {
      SharedPreferences.setMockInitialValues({});
      bool shouldFailUnauthorized = false;

      final api = _FakeApiService(
        onGetNewTrainees: () async {
          if (shouldFailUnauthorized) {
            final opts = RequestOptions(path: 'api/Account/GetNewUsers');
            throw DioException(
              requestOptions: opts,
              response: Response<dynamic>(
                requestOptions: opts,
                statusCode: 401,
                data: '',
              ),
              type: DioExceptionType.badResponse,
            );
          }
          return [
            TraineeModel(
              id: 'u1',
              userName: 'Mohamed',
              email: 'm@example.com',
              long: 175,
              weight: 75,
              age: 26,
              startPackage: null,
              endPackage: null,
              name: 'VIP',
              duration: 90,
              oldPrice: 1000,
              newPrice: 800,
              gender: 'male',
            ),
          ];
        },
      );

      final repo = TraineesRepository(api);
      final cubit = TraineeCubit(repo);

      await cubit.getNewTrainees(forceRefresh: true);
      expect(cubit.state, isA<TraineeSuccess>());

      shouldFailUnauthorized = true;
      await cubit.getNewTrainees(forceRefresh: true);

      expect(cubit.state, isA<TraineeFailure>());
      expect(cubit.isShowingCachedData, isFalse);
      expect(cubit.lastErrorStatusCode, equals(401));

      await cubit.close();
    });
  });
}

class _FakeApiService implements ApiService {
  _FakeApiService({required this.onGetNewTrainees});

  final Future<List<TraineeModel>> Function() onGetNewTrainees;

  @override
  Future<List<TraineeModel>> getNewTrainees() => onGetNewTrainees();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
