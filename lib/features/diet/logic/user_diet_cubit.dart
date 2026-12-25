import 'dart:convert';
import 'dart:developer';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/features/diet/logic/user_diet_state.dart';
import 'package:team_ar/features/diet/model/user_diet.dart';
import 'package:team_ar/features/diet/repos/user_diet_repository.dart';

class UserDietCubit extends Cubit<UserDietState> {
  UserDietCubit() : super(const UserDietState.initial());
  final UserDietRepository repo = UserDietRepository(getIt<ApiService>());
  List<UserDiet>? _cachedDiet;

  Future<String> _cacheKeyForUser(String? userId) async {
    final effectiveId = (userId != null && userId.trim().isNotEmpty)
        ? userId.trim()
        : await SharedPreferencesHelper.getString(AppConstants.userId);
    if (effectiveId != null && effectiveId.isNotEmpty) {
      return '${AppConstants.userDiet}_$effectiveId';
    }
    return AppConstants.userDiet;
  }

  /// Loads locally cached diet data scoped to the active user.
  Future<void> loadCachedDiet({String? userId}) async {
    final key = await _cacheKeyForUser(userId);
    String? cachedDietJson = await SharedPreferencesHelper.getString(key);
    if ((cachedDietJson == null || cachedDietJson.isEmpty) &&
        key != AppConstants.userDiet) {
      cachedDietJson =
          await SharedPreferencesHelper.getString(AppConstants.userDiet);
    }

    if (cachedDietJson != null && cachedDietJson.isNotEmpty) {
      try {
        final List<dynamic> dietList = jsonDecode(cachedDietJson);
        final List<UserDiet> userDiet = dietList
            .whereType<Map>()
            .map((item) => UserDiet.fromJson(Map<String, dynamic>.from(item)))
            .toList();
        _cachedDiet = userDiet;
        if (!isClosed) emit(UserDietState.success(userDiet));
      } catch (e) {
        log('Error parsing cached diet: $e');
      }
    }
  }

  Future<void> getUserDiet({String? userId}) async {
    if (_cachedDiet == null && state is! UserDietSuccess) {
      emit(const UserDietState.loading());
    }

    final result = await repo.getUserDiet(id: userId);
    if (isClosed) return;

    result?.when(
      success: (data) async {
        _cachedDiet = data;
        if (data.isNotEmpty) {
          try {
            final key = await _cacheKeyForUser(userId);
            await SharedPreferencesHelper.setString(
              key,
              jsonEncode(data.map((diet) => diet.toJson()).toList()),
            );
          } catch (e) {
            log('Error caching user diet: $e');
          }
        }
        if (!isClosed) emit(UserDietState.success(data));
      },
      failure: (error) async {
        if (_cachedDiet != null && _cachedDiet!.isNotEmpty) {
          if (!isClosed) emit(UserDietState.success(_cachedDiet!));
          return;
        }
        await loadCachedDiet(userId: userId);
        if (_cachedDiet != null && _cachedDiet!.isNotEmpty) {
          return;
        }
        if (!isClosed) emit(UserDietState.failure(error));
      },
    );
  }

  void removeUserDiet(String userId) async {
    emit(const UserDietState.loading());
    final result = await repo.removeUserDiet(userId);
    result.when(
      success: (data) {
        getUserDiet(userId: userId);
      },
      failure: (error) => emit(UserDietState.failure(error)),
    );
  }
}
