import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

class AiPlansState {
  final bool isBusy;
  final AiWorkoutPlanDraft? workoutDraft;
  final AiNutritionPlanDraft? nutritionDraft;
  final AiPlanDiffRevision? pendingRevision;
  final AiPlanDiffRevision? lastAppliedRevision;
  final List<AiCatalogExercise> alternatives;
  final String? infoMessage;
  final String? errorMessage;

  const AiPlansState({
    this.isBusy = false,
    this.workoutDraft,
    this.nutritionDraft,
    this.pendingRevision,
    this.lastAppliedRevision,
    this.alternatives = const [],
    this.infoMessage,
    this.errorMessage,
  });

  AiPlansState copyWith({
    bool? isBusy,
    AiWorkoutPlanDraft? workoutDraft,
    AiNutritionPlanDraft? nutritionDraft,
    AiPlanDiffRevision? pendingRevision,
    AiPlanDiffRevision? lastAppliedRevision,
    List<AiCatalogExercise>? alternatives,
    String? infoMessage,
    String? errorMessage,
    bool clearPending = false,
    bool clearMessages = false,
  }) =>
      AiPlansState(
        isBusy: isBusy ?? this.isBusy,
        workoutDraft: workoutDraft ?? this.workoutDraft,
        nutritionDraft: nutritionDraft ?? this.nutritionDraft,
        pendingRevision:
            clearPending ? null : (pendingRevision ?? this.pendingRevision),
        lastAppliedRevision: lastAppliedRevision ?? this.lastAppliedRevision,
        alternatives: alternatives ?? this.alternatives,
        infoMessage: clearMessages ? null : (infoMessage ?? this.infoMessage),
        errorMessage:
            clearMessages ? null : (errorMessage ?? this.errorMessage),
      );
}

class AiPlansCubit extends Cubit<AiPlansState> {
  final AiAssistantRepository _repo;

  AiPlansCubit(this._repo) : super(const AiPlansState());

  Future<void> generateWorkout({
    required String userId,
    required String goal,
    required int daysPerWeek,
    required String level,
    required List<String> equipment,
  }) async {
    if (state.isBusy) return;
    emit(state.copyWith(isBusy: true, clearMessages: true));
    final res = await _repo.generateWorkoutPlan(
      userId: userId,
      goal: goal,
      daysPerWeek: daysPerWeek,
      level: level,
      equipment: equipment,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          isBusy: false,
          workoutDraft: data,
          infoMessage: 'تم حفظ المسودة — راجعها واعتمدها قبل الإرسال للمتدرب.',
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isBusy: false, errorMessage: message));
    }
  }

  Future<void> generateNutrition({
    required String userId,
    required String goal,
    required double weightKg,
    required List<String> restrictions,
  }) async {
    if (state.isBusy) return;
    emit(state.copyWith(isBusy: true, clearMessages: true));
    final res = await _repo.generateNutritionPlan(
      userId: userId,
      goal: goal,
      weightKg: weightKg,
      restrictions: restrictions,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(isBusy: false, nutritionDraft: data));
      case AiFailure(:final message):
        emit(state.copyWith(isBusy: false, errorMessage: message));
    }
  }

  Future<void> parseCommandToPreview({
    required String coachId,
    required String traineeId,
    required String planId,
    required String transcript,
    required Map<String, Object?> currentPlan,
  }) async {
    final clean = transcript.trim();
    if (clean.isEmpty || state.isBusy) return;
    emit(state.copyWith(isBusy: true, clearMessages: true));
    final res = await _repo.parseVoiceIntent(
      coachId: coachId,
      traineeId: traineeId,
      planId: planId,
      transcript: clean,
      currentPlan: currentPlan,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        if (data.revision == null) {
          emit(state.copyWith(
            isBusy: false,
            infoMessage:
                data.clarificationQuestion ?? 'ممكن توضح التعديل المطلوب أكتر؟',
          ));
        } else {
          emit(state.copyWith(isBusy: false, pendingRevision: data.revision));
        }
      case AiFailure(:final message):
        emit(state.copyWith(isBusy: false, errorMessage: message));
    }
  }

  Future<void> confirmPendingRevision({required String coachId}) async {
    final pending = state.pendingRevision;
    if (pending == null || state.isBusy) return;
    emit(state.copyWith(isBusy: true, clearMessages: true));
    final res = await _repo.applyPlanRevision(
      coachId: coachId,
      revision: pending,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          isBusy: false,
          clearPending: true,
          lastAppliedRevision: data,
          infoMessage: 'تم تطبيق التعديل بنجاح — يمكنك التراجع الآن.',
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isBusy: false, errorMessage: message));
    }
  }

  void cancelPendingRevision() => emit(state.copyWith(clearPending: true));

  Future<void> undoLastApplied({required String coachId}) async {
    final applied = state.lastAppliedRevision;
    if (applied == null || state.isBusy) return;
    emit(state.copyWith(isBusy: true, clearMessages: true));
    final res = await _repo.undoPlanRevision(
      coachId: coachId,
      revision: applied,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          isBusy: false,
          lastAppliedRevision: data,
          infoMessage: 'تم التراجع واسترجاع النسخة السابقة بالكامل.',
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isBusy: false, errorMessage: message));
    }
  }

  Future<void> loadAlternatives({
    required String userId,
    required String exerciseName,
    required String primaryMuscle,
    required List<String> equipment,
  }) async {
    if (state.isBusy) return;
    emit(state.copyWith(isBusy: true, clearMessages: true));
    final res = await _repo.getExerciseAlternatives(
      userId: userId,
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      availableEquipment: equipment,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(isBusy: false, alternatives: data));
      case AiFailure(:final message):
        emit(state.copyWith(isBusy: false, errorMessage: message));
    }
  }
}
