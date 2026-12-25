import 'dart:developer';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/network/api_error_model.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/logic/trainees_state.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';

class TraineeCubit extends Cubit<TraineeState> {
  TraineeCubit(this.traineesRepository) : super(const TraineeState.initial());
  final TraineesRepository traineesRepository;

  bool isShowingCachedData = false;
  int? lastErrorStatusCode;
  bool _isFetchingNew = false;
  DateTime? _lastNewFetchAt;

  static const Duration _resumeThrottle = Duration(seconds: 5);

  /// Loads newly registered trainees for the admin home dashboard.
  ///
  /// When [forceRefresh] is `false`, rapid calls within 5 seconds or concurrent
  /// fetches are ignored to prevent request storms on app resume.
  Future<void> getNewTrainees({bool forceRefresh = false}) async {
    if (_isFetchingNew) return;
    if (!forceRefresh &&
        _lastNewFetchAt != null &&
        DateTime.now().difference(_lastNewFetchAt!) < _resumeThrottle &&
        state is TraineeSuccess) {
      return;
    }

    _isFetchingNew = true;
    emit(const TraineeState.loading());

    try {
      final response = await traineesRepository.getNewTrainees();
      if (isClosed) return;

      await response.when(
        success: (trainees) async {
          isShowingCachedData = false;
          lastErrorStatusCode = null;
          _lastNewFetchAt = DateTime.now();
          emit(TraineeState.success(trainees));
        },
        failure: (error) async {
          await _handleListFailure(
            error: error,
            loadCache: traineesRepository.getCachedNewTrainees,
          );
        },
      );
    } finally {
      _isFetchingNew = false;
    }
  }

  Future<void> getAllTrainees() async {
    emit(const TraineeState.loading());

    final response = await traineesRepository.getAllTrainees();
    if (isClosed) return;

    await response.when(
      success: (trainees) async {
        isShowingCachedData = false;
        lastErrorStatusCode = null;
        emit(TraineeState.success(_filterNonAdminOrSubscribed(trainees)));
      },
      failure: (error) async {
        await _handleListFailure(
          error: error,
          loadCache: () async => _filterNonAdminOrSubscribed(
            await traineesRepository.getCachedAllTrainees(),
          ),
        );
      },
    );
  }

  Future<void> getUsersAboutToExpired() async {
    emit(const TraineeState.loading());

    final response = await traineesRepository.getUsersAboutToExpired();
    if (isClosed) return;

    await response.when(
      success: (trainees) async {
        isShowingCachedData = false;
        lastErrorStatusCode = null;
        emit(TraineeState.success(trainees));
      },
      failure: (error) async {
        await _handleListFailure(
          error: error,
          loadCache: traineesRepository.getCachedExpiringTrainees,
        );
      },
    );
  }

  static List<TraineeModel> _filterNonAdminOrSubscribed(
    List<TraineeModel> trainees,
  ) {
    return trainees
        .where(
          (user) =>
              user.role?.toLowerCase() != 'admin' || user.endPackage != null,
        )
        .toList();
  }

  Future<void> _handleListFailure({
    required ApiErrorModel error,
    required Future<List<TraineeModel>> Function() loadCache,
  }) async {
    lastErrorStatusCode = error.statusCode;
    final isAuthFailure = error.statusCode == 401 || error.statusCode == 403;

    if (!isAuthFailure) {
      final cached = await loadCache();
      if (isClosed) return;
      if (cached.isNotEmpty) {
        log('TraineeCubit: serving ${cached.length} cached trainees after network failure');
        isShowingCachedData = true;
        emit(TraineeState.success(cached));
        return;
      }
    }

    isShowingCachedData = false;
    final message = error.getErrorsMessage() ??
        (isAuthFailure
            ? safeTr(
                'errors.sessionExpired',
                fallback: 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مرة أخرى',
              )
            : safeTr(
                'errors.serverConnectionRetry',
                fallback: 'تعذر تحميل البيانات من الخادم، يرجى المحاولة مرة أخرى',
              ));
    emit(TraineeState.failure(message));
  }
}
