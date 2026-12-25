import 'dart:convert';
import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:team_ar/core/network/api_endpoints.dart';
import 'package:team_ar/core/network/api_result.dart';
import 'package:team_ar/core/network/dio_factory.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/user_info/model/trainee_model.dart';
import '../../../../core/network/api_error_handler.dart';
import '../../../../core/network/api_service.dart';

class TraineesRepository {
  final ApiService apiService;

  TraineesRepository(this.apiService);

  static const _newTraineesCacheKey = 'cached_new_trainees_v1';
  static const _allTraineesCacheKey = 'cached_all_trainees_v1';
  static const _expiringTraineesCacheKey = 'cached_expiring_trainees_v1';

  Future<ApiResult<List<TraineeModel>>> getAllTrainees() async {
    try {
      final List<TraineeModel> trainees = await apiService.getAllTrainees();
      await _saveTraineeCache(_allTraineesCacheKey, trainees);
      return ApiResult.success(trainees);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<List<TraineeModel>>> getNewTrainees() async {
    try {
      final List<TraineeModel> trainees = await apiService.getNewTrainees();
      await _saveTraineeCache(_newTraineesCacheKey, trainees);
      return ApiResult.success(trainees);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<List<TraineeModel>>> getUsersAboutToExpired() async {
    try {
      final List<TraineeModel> trainees =
          await apiService.getUsersAboutToExpired();
      await _saveTraineeCache(_expiringTraineesCacheKey, trainees);
      return ApiResult.success(trainees);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  /// Returns previously cached new trainees for non-auth offline fallback.
  Future<List<TraineeModel>> getCachedNewTrainees() =>
      _loadTraineeCache(_newTraineesCacheKey);

  /// Returns previously cached full trainee list for non-auth offline fallback.
  Future<List<TraineeModel>> getCachedAllTrainees() =>
      _loadTraineeCache(_allTraineesCacheKey);

  /// Returns previously cached expiring trainees for non-auth offline fallback.
  Future<List<TraineeModel>> getCachedExpiringTrainees() =>
      _loadTraineeCache(_expiringTraineesCacheKey);

  Future<void> _saveTraineeCache(
    String key,
    List<TraineeModel> trainees,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(trainees.map((e) => e.toJson()).toList());
      await prefs.setString(key, encoded);
    } catch (e) {
      log('TraineesRepository cache save error ($key): $e');
    }
  }

  Future<List<TraineeModel>> _loadTraineeCache(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => TraineeModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      log('TraineesRepository cache read error ($key): $e');
      return const [];
    }
  }

  Future<ApiResult<TraineeModel>> getLoggedUser(String id) async {
    try {
      TraineeModel trainee = await apiService.getLoggedUserData(id);
      await saveLoggedUserCache(id, trainee);
      return ApiResult.success(trainee);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  /// Returns cached logged-in user profile for non-auth offline fallback.
  Future<TraineeModel?> getCachedLoggedUser(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('cached_logged_user_v1_$id');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return TraineeModel.fromJson(Map<String, dynamic>.from(decoded));
      }
      return null;
    } catch (e) {
      log('TraineesRepository logged user cache read error: $e');
      return null;
    }
  }

  /// Persists the logged-in user's [TraineeModel] locally for offline resilience.
  Future<void> saveLoggedUserCache(String id, TraineeModel trainee) async {
    if (id.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'cached_logged_user_v1_$id',
        jsonEncode(trainee.toJson()),
      );
    } catch (e) {
      log('TraineesRepository logged user cache save error: $e');
    }
  }

  Future<ApiResult<TrainerModel>> getTrainer(String id) async {
    try {
      log('trainee Response:');
      final response = await apiService.getTrainer(id);
      log('trainee Response: ${response.userName}');

      return ApiResult.success(response);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<void>> updateUserImage(userImage, userId) async {
    final dio = await DioFactory.getDio();
    try {
      // Prepare FormData
      final formData = FormData.fromMap({
        'UserId': userId,
        'Image': await MultipartFile.fromFile(
          userImage.path,
          filename: userImage.path.split('/').last,
          contentType: MediaType('image', 'jpeg'),
        ),
      });

      // Make the PUT request
      await dio.put(
        ApiEndPoints.baseUrl + ApiEndPoints.updateUserImage,
        data: formData,
      );

      log('updateUserImage Response: ');
      return const ApiResult.success(null);
    } catch (e) {
      log('updateUserImage Error: $e');
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<void>> updateUserPackage(Map<String, dynamic> body) async {
    try {
      log('Update User ');
      final response = await apiService.updateUserPackage(body);

      return ApiResult.success(response);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<void>> sendFcmToken(Map<String, dynamic> body) async {
    try {
      log('Send Fcm Token for User ');
      final response = await apiService.sendFcmToken(body);

      return ApiResult.success(response);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<void>> updateUserPayment(String userId) async {
    try {
      log('Update User Payment Status');
      final response = await apiService.updateUserPayment(userId);

      return ApiResult.success(response);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }

  Future<ApiResult<void>> deleteUser() async {
    try {
      log('Delete User ');
      final response = await apiService.deleteUser();

      return ApiResult.success(response);
    } catch (e) {
      return ApiResult.failure(ApiErrorHandler.handle(e));
    }
  }
}
