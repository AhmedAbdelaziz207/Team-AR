import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/api_service.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';

class AiLoadedContext {
  final String displayName;
  final List<AiTraineeProfileSummary> trainees;
  final Map<String, Object?> coachStats;
  final AiTraineeProfileSummary? focusTrainee;
  final bool coachHasFaqs;

  const AiLoadedContext({
    required this.displayName,
    this.trainees = const [],
    this.coachStats = const {},
    this.focusTrainee,
    this.coachHasFaqs = false,
  });
}

/// Loads REAL trainee profiles (weight, height, age, goal, pains, allergies, days),
/// real coach metrics (active/new/expiring/revenue), and FAQ presence so the Copilot
/// never runs blind or invents hardcoded defaults like "78 kg".
class AiContextLoaderService {
  final AiAssistantRepository _aiRepo;

  AiContextLoaderService(this._aiRepo);

  Future<AiLoadedContext> load({
    required String userId,
    required String coachId,
    required bool isCoach,
    String? focusTraineeId,
    List<Map<String, String>> initialBriefs = const [],
    Map<String, Object?> initialStats = const {},
  }) async {
    final storedName =
        (await SharedPreferencesHelper.getString(AppConstants.userName))
                ?.trim() ??
            '';

    if (!isCoach) {
      AiTraineeProfileSummary? self;
      try {
        final repo = TraineesRepository(getIt<ApiService>());
        TraineeModel? m = await repo.getCachedLoggedUser(userId);
        if (m == null && userId.isNotEmpty) {
          final remote = await repo.getLoggedUser(userId);
          m = remote.whenOrNull(success: (t) => t);
        }
        if (m != null) self = AiTraineeProfileSummary.fromModel(m);
      } catch (_) {}

      final faqRes = await _aiRepo.listFaqs(coachId: coachId);
      final hasFaqs = faqRes is AiSuccess<List<AiFaqItem>> &&
          faqRes.data.isNotEmpty;

      return AiLoadedContext(
        displayName: self?.name ?? storedName,
        focusTrainee: self,
        coachHasFaqs: hasFaqs,
      );
    }

    // Coach: load full real trainee records (cached first, then live refresh)
    final allModels = <String, TraineeModel>{};
    int newCount = 0;
    int expiringCount = 0;
    try {
      final repo = TraineesRepository(getIt<ApiService>());
      final cachedAll = await repo.getCachedAllTrainees();
      for (final t in cachedAll) {
        final id = (t.id ?? '').trim();
        if (id.isNotEmpty) allModels[id] = t;
      }
      final cachedNew = await repo.getCachedNewTrainees();
      newCount = cachedNew.length;
      final cachedExp = await repo.getCachedExpiringTrainees();
      expiringCount = cachedExp.length;

      // Refresh live in parallel for accurate metrics (non-blocking fail-soft)
      final liveRes = await Future.wait([
        repo.getAllTrainees(),
        repo.getNewTrainees(),
        repo.getUsersAboutToExpired(),
      ]);
      liveRes[0].whenOrNull(success: (list) {
        for (final t in list) {
          final id = (t.id ?? '').trim();
          if (id.isNotEmpty) allModels[id] = t;
        }
      });
      liveRes[1].whenOrNull(success: (list) => newCount = list.length);
      liveRes[2].whenOrNull(success: (list) => expiringCount = list.length);

      if (focusTraineeId != null &&
          focusTraineeId.isNotEmpty &&
          !allModels.containsKey(focusTraineeId)) {
        final one = await repo.getCachedLoggedUser(focusTraineeId);
        if (one != null) {
          allModels[focusTraineeId] = one;
        } else {
          final remoteOne = await repo.getLoggedUser(focusTraineeId);
          remoteOne.whenOrNull(success: (t) => allModels[focusTraineeId] = t);
        }
      }
    } catch (_) {}

    final merged = <String, AiTraineeProfileSummary>{};
    for (final b in initialBriefs) {
      final s = AiTraineeProfileSummary.fromBriefMap(b);
      if (s.id.isNotEmpty) merged[s.id] = s;
    }
    for (final m in allModels.values) {
      final s = AiTraineeProfileSummary.fromModel(m);
      if (s.id.isNotEmpty) merged[s.id] = s;
    }

    final trainees = merged.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    final now = DateTime.now();
    double revenueThisMonth = 0;
    for (final t in allModels.values) {
      final st = t.startPackage;
      final price = (t.newPrice ?? 0).toDouble();
      if (price > 0 &&
          st != null &&
          st.year == now.year &&
          st.month == now.month) {
        revenueThisMonth += price;
      }
    }

    final stats = <String, Object?>{
      ...initialStats,
      'active_trainees': trainees.length,
      'new_trainees': newCount,
      'expiring_soon': expiringCount,
      'revenue_this_month': revenueThisMonth.round(),
      'pending_checkins': newCount,
    };

    AiTraineeProfileSummary? focused;
    if (focusTraineeId != null && focusTraineeId.trim().isNotEmpty) {
      focused = merged[focusTraineeId.trim()];
    }

    return AiLoadedContext(
      displayName: storedName.isNotEmpty ? storedName : 'كابتن',
      trainees: trainees,
      coachStats: stats,
      focusTrainee: focused,
    );
  }
}
