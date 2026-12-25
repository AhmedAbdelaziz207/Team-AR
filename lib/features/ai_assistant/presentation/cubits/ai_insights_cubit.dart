import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

class AiInsightsState {
  final bool isLoading;
  final bool isAskingMetric;
  final AiTraineeStatusData? status;
  final List<AiPriorityAlertItem> alerts;
  final AiWeeklySummaryData? weeklySummary;
  final AiWeekComparisonData? comparison;
  final AiMetricResultData? metricResult;
  final String? errorMessage;

  const AiInsightsState({
    this.isLoading = false,
    this.isAskingMetric = false,
    this.status,
    this.alerts = const [],
    this.weeklySummary,
    this.comparison,
    this.metricResult,
    this.errorMessage,
  });

  AiInsightsState copyWith({
    bool? isLoading,
    bool? isAskingMetric,
    AiTraineeStatusData? status,
    List<AiPriorityAlertItem>? alerts,
    AiWeeklySummaryData? weeklySummary,
    AiWeekComparisonData? comparison,
    AiMetricResultData? metricResult,
    String? errorMessage,
    bool clearError = false,
  }) =>
      AiInsightsState(
        isLoading: isLoading ?? this.isLoading,
        isAskingMetric: isAskingMetric ?? this.isAskingMetric,
        status: status ?? this.status,
        alerts: alerts ?? this.alerts,
        weeklySummary: weeklySummary ?? this.weeklySummary,
        comparison: comparison ?? this.comparison,
        metricResult: metricResult ?? this.metricResult,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class AiInsightsCubit extends Cubit<AiInsightsState> {
  final AiAssistantRepository _repo;

  AiInsightsCubit(this._repo) : super(const AiInsightsState());

  Future<void> loadCoachOverview({
    required String userId,
    required List<Map<String, String>> trainees,
    String? focusTraineeId,
    String? focusTraineeName,
  }) async {
    if (state.isLoading) return;
    emit(state.copyWith(isLoading: true, clearError: true));

    final alertsFuture = _repo.getPriorityAlerts(
      userId: userId,
      trainees: trainees,
    );
    final summaryFuture = _repo.getWeeklySummary(
      userId: userId,
      trainees: trainees,
      traineeId: focusTraineeId,
    );
    final statusFuture = (focusTraineeId != null && focusTraineeId.isNotEmpty)
        ? _repo.getTraineeStatus(
            userId: userId,
            traineeId: focusTraineeId,
            traineeName: focusTraineeName ?? 'المتدرب',
          )
        : Future<AiResult<AiTraineeStatusData>?>.value(null);
    final compareFuture = (focusTraineeId != null && focusTraineeId.isNotEmpty)
        ? _repo.compareWeeks(userId: userId, traineeId: focusTraineeId)
        : Future<AiResult<AiWeekComparisonData>?>.value(null);

    final alertsRes = await alertsFuture;
    final summaryRes = await summaryFuture;
    final statusRes = await statusFuture;
    final compareRes = await compareFuture;
    if (isClosed) return;

    String? firstError;
    if (alertsRes is AiFailure<List<AiPriorityAlertItem>>) {
      firstError = alertsRes.message;
    }
    if (firstError == null && summaryRes is AiFailure<AiWeeklySummaryData>) {
      firstError = summaryRes.message;
    }

    emit(state.copyWith(
      isLoading: false,
      alerts: alertsRes is AiSuccess<List<AiPriorityAlertItem>>
          ? alertsRes.data
          : state.alerts,
      weeklySummary: summaryRes is AiSuccess<AiWeeklySummaryData>
          ? summaryRes.data
          : state.weeklySummary,
      status: statusRes is AiSuccess<AiTraineeStatusData>
          ? statusRes.data
          : state.status,
      comparison: compareRes is AiSuccess<AiWeekComparisonData>
          ? compareRes.data
          : state.comparison,
      errorMessage: firstError,
    ));
  }

  Future<void> loadTraineeInsights({
    required String userId,
    required String traineeId,
    required String traineeName,
  }) async {
    if (state.isLoading) return;
    emit(state.copyWith(isLoading: true, clearError: true));

    final statusRes = await _repo.getTraineeStatus(
      userId: userId,
      traineeId: traineeId,
      traineeName: traineeName,
    );
    final compareRes = await _repo.compareWeeks(
      userId: userId,
      traineeId: traineeId,
    );
    if (isClosed) return;

    emit(state.copyWith(
      isLoading: false,
      status: statusRes is AiSuccess<AiTraineeStatusData>
          ? statusRes.data
          : null,
      comparison: compareRes is AiSuccess<AiWeekComparisonData>
          ? compareRes.data
          : null,
      errorMessage: statusRes is AiFailure<AiTraineeStatusData>
          ? statusRes.message
          : (compareRes is AiFailure<AiWeekComparisonData>
              ? compareRes.message
              : null),
    ));
  }

  Future<void> askMetric({
    required String userId,
    required String question,
    required Map<String, Object?> coachStats,
  }) async {
    final clean = question.trim();
    if (clean.isEmpty || state.isAskingMetric) return;
    emit(state.copyWith(isAskingMetric: true, clearError: true));

    final res = await _repo.askMetrics(
      userId: userId,
      question: clean,
      coachStats: coachStats,
    );
    if (isClosed) return;

    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(isAskingMetric: false, metricResult: data));
      case AiFailure(:final message):
        emit(state.copyWith(isAskingMetric: false, errorMessage: message));
    }
  }
}
