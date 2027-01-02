import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:team_ar/features/ai_assistant/services/ai_context_loader_service.dart';

class AiCopilotState {
  final bool isInitializing;
  final bool isSending;
  final bool isMutating;
  final String displayName;
  final List<AiTraineeProfileSummary> trainees;
  final Map<String, Object?> coachStats;
  final AiTraineeProfileSummary? selectedTrainee;
  final bool coachHasFaqs;
  final bool faqMode;
  final List<AiCopilotMessage> messages;
  final String? errorMessage;

  const AiCopilotState({
    this.isInitializing = false,
    this.isSending = false,
    this.isMutating = false,
    this.displayName = '',
    this.trainees = const [],
    this.coachStats = const {},
    this.selectedTrainee,
    this.coachHasFaqs = false,
    this.faqMode = false,
    this.messages = const [],
    this.errorMessage,
  });

  AiCopilotState copyWith({
    bool? isInitializing,
    bool? isSending,
    bool? isMutating,
    String? displayName,
    List<AiTraineeProfileSummary>? trainees,
    Map<String, Object?>? coachStats,
    AiTraineeProfileSummary? selectedTrainee,
    bool clearSelectedTrainee = false,
    bool? coachHasFaqs,
    bool? faqMode,
    List<AiCopilotMessage>? messages,
    String? errorMessage,
    bool clearError = false,
  }) =>
      AiCopilotState(
        isInitializing: isInitializing ?? this.isInitializing,
        isSending: isSending ?? this.isSending,
        isMutating: isMutating ?? this.isMutating,
        displayName: displayName ?? this.displayName,
        trainees: trainees ?? this.trainees,
        coachStats: coachStats ?? this.coachStats,
        selectedTrainee: clearSelectedTrainee
            ? null
            : (selectedTrainee ?? this.selectedTrainee),
        coachHasFaqs: coachHasFaqs ?? this.coachHasFaqs,
        faqMode: faqMode ?? this.faqMode,
        messages: messages ?? this.messages,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class AiCopilotCubit extends Cubit<AiCopilotState> {
  final AiAssistantRepository _repo;
  final AiContextLoaderService _contextLoader;
  final String userId;
  final String coachId;
  final bool isCoach;

  AiCopilotCubit(
    this._repo, {
    required this.userId,
    required this.coachId,
    required this.isCoach,
    AiTraineeProfileSummary? initialTrainee,
  })  : _contextLoader = AiContextLoaderService(_repo),
        super(AiCopilotState(selectedTrainee: initialTrainee));

  Future<void> initialize({
    String? focusTraineeId,
    List<Map<String, String>> initialBriefs = const [],
    Map<String, Object?> initialStats = const {},
  }) async {
    if (state.isInitializing) return;
    emit(state.copyWith(isInitializing: true));
    final loaded = await _contextLoader.load(
      userId: userId,
      coachId: coachId,
      isCoach: isCoach,
      focusTraineeId: focusTraineeId ?? state.selectedTrainee?.id,
      initialBriefs: initialBriefs,
      initialStats: initialStats,
    );
    if (isClosed) return;
    emit(state.copyWith(
      isInitializing: false,
      displayName: loaded.displayName,
      trainees: loaded.trainees,
      coachStats: loaded.coachStats,
      selectedTrainee: loaded.focusTrainee ?? state.selectedTrainee,
      coachHasFaqs: loaded.coachHasFaqs,
    ));
  }

  void selectTrainee(AiTraineeProfileSummary trainee) {
    emit(state.copyWith(selectedTrainee: trainee, clearError: true));
  }

  void clearSelectedTrainee() {
    emit(state.copyWith(clearSelectedTrainee: true, clearError: true));
  }

  void toggleFaqMode(bool enabled) {
    emit(state.copyWith(faqMode: enabled, clearError: true));
  }

  void resetChat() {
    emit(state.copyWith(messages: const [], clearError: true));
  }

  Future<void> sendMessage(String rawText) async {
    final clean = rawText.trim();
    if (clean.isEmpty || state.isSending) return;

    final userMsg = AiCopilotMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: clean,
      createdAt: DateTime.now(),
    );

    final historyPayload = state.messages
        .where((m) => m.text.isNotEmpty)
        .toList()
        .reversed
        .take(10)
        .toList()
        .reversed
        .map((m) => {
              'role': m.isUser ? 'user' : 'assistant',
              'text': m.text,
            })
        .toList();

    emit(state.copyWith(
      messages: [...state.messages, userMsg],
      isSending: true,
      clearError: true,
    ));

    final res = await _repo.sendCopilotTurn(
      userId: userId,
      coachId: coachId,
      isCoach: isCoach,
      displayName: state.displayName,
      message: clean,
      history: historyPayload,
      focusTrainee: state.selectedTrainee,
      trainees: isCoach ? state.trainees : const [],
      coachStats: isCoach ? state.coachStats : const {},
      faqMode: !isCoach && state.faqMode,
    );
    if (isClosed) return;

    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          messages: [...state.messages, data.message],
          selectedTrainee: (isCoach && data.selectedTrainee != null)
              ? data.selectedTrainee
              : state.selectedTrainee,
          isSending: false,
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isSending: false, errorMessage: message));
    }
  }

  Future<void> generateCustomPlan({
    required String planType,
    required String goal,
    required double weightKg,
    required int daysPerWeek,
    required String level,
    required List<String> equipment,
    required List<String> restrictions,
  }) async {
    if (state.isSending) return;
    emit(state.copyWith(isSending: true, clearError: true));
    final target = state.selectedTrainee;

    if (planType == 'workout') {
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
          final msg = AiCopilotMessage(
            id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text: target != null
                ? 'تم تحديث مسودة التمرين لـ «${target.name}» بناءً على معطياتك:'
                : 'دي مسودة التمرين المعدّلة ($daysPerWeek أيام · $goal):',
            intent: 'workout_plan',
            card: CopilotWorkoutDraftCard(
              draft: data,
              traineeId: target?.id,
              traineeName: target?.name,
            ),
            createdAt: DateTime.now(),
          );
          emit(state.copyWith(
            isSending: false,
            messages: [...state.messages, msg],
          ));
        case AiFailure(:final message):
          emit(state.copyWith(isSending: false, errorMessage: message));
      }
      return;
    }

    final res = await _repo.generateNutritionPlan(
      userId: userId,
      goal: goal,
      weightKg: weightKg,
      heightCm: target?.heightCm,
      age: target?.age,
      gender: target?.gender,
      trainingDays: daysPerWeek,
      mealsCount: target?.mealsCount,
      foodSystem: target?.foodSystem,
      restrictions: restrictions,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        final method = (target?.hasCompleteNutritionProfile ?? false)
            ? 'mifflin_st_jeor'
            : 'weight_estimate';
        final msg = AiCopilotMessage(
          id: 'ai_${DateTime.now().microsecondsSinceEpoch}',
          isUser: false,
          text: target != null
              ? 'تم تحديث مسودة التغذية لـ «${target.name}» (${weightKg.round()} كجم · $goal):'
              : 'دي مسودة التغذية (${weightKg.round()} كجم · $goal):',
          intent: 'nutrition_plan',
          card: CopilotNutritionDraftCard(
            draft: data,
            calculationMethod: method,
            traineeId: target?.id,
            traineeName: target?.name,
          ),
          createdAt: DateTime.now(),
        );
        emit(state.copyWith(
          isSending: false,
          messages: [...state.messages, msg],
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isSending: false, errorMessage: message));
    }
  }

  Future<void> commitWorkout({
    required String messageId,
    required AiWorkoutPlanDraft draft,
    String? traineeId,
  }) async {
    final targetId = (traineeId ?? state.selectedTrainee?.id ?? '').trim();
    if (targetId.isEmpty || state.isMutating) return;
    emit(state.copyWith(isMutating: true, clearError: true));
    final res = await _repo.commitWorkoutDraft(
      coachId: coachId,
      traineeId: targetId,
      draft: draft,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        _replaceMessageCard(messageId, CopilotPlanDiffCard(data));
        emit(state.copyWith(isMutating: false));
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }

  Future<void> commitNutrition({
    required String messageId,
    required AiNutritionPlanDraft draft,
    String? traineeId,
  }) async {
    final targetId = (traineeId ?? state.selectedTrainee?.id ?? '').trim();
    if (targetId.isEmpty || state.isMutating) return;
    emit(state.copyWith(isMutating: true, clearError: true));
    final res = await _repo.commitNutritionDraft(
      coachId: coachId,
      traineeId: targetId,
      draft: draft,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        _replaceMessageCard(messageId, CopilotPlanDiffCard(data));
        emit(state.copyWith(isMutating: false));
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }

  Future<void> applyRevision({
    required String messageId,
    required AiPlanDiffRevision revision,
  }) async {
    if (state.isMutating) return;
    emit(state.copyWith(isMutating: true, clearError: true));
    final res = await _repo.applyPlanRevision(
      coachId: coachId,
      revision: revision,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        _replaceMessageCard(messageId, CopilotPlanDiffCard(data));
        emit(state.copyWith(isMutating: false));
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }

  Future<void> undoRevision({
    required String messageId,
    required AiPlanDiffRevision revision,
  }) async {
    if (state.isMutating) return;
    emit(state.copyWith(isMutating: true, clearError: true));
    final res = await _repo.undoPlanRevision(
      coachId: coachId,
      revision: revision,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        _replaceMessageCard(messageId, CopilotPlanDiffCard(data));
        emit(state.copyWith(isMutating: false));
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }

  void _replaceMessageCard(String messageId, AiCopilotInlineCard nextCard) {
    final next = state.messages
        .map((m) => m.id == messageId ? m.copyWith(card: nextCard) : m)
        .toList();
    emit(state.copyWith(messages: next));
  }

  Future<void> sendFeedback({
    required String featureFlag,
    required String rating,
    String? requestRef,
    String? reason,
  }) =>
      _repo.submitFeedback(
        userId: userId,
        featureFlag: featureFlag,
        rating: rating,
        requestRef: requestRef,
        reason: reason,
      );
}
