import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_fusion_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/services/ai_fusion_service.dart';

class AiFusionState {
  final bool isLoading;
  final bool isMutating;
  final List<AiFridayTriageCardData> triageCards;
  final List<AiCoachDnaRuleItem> dnaRules;
  final String? infoMessage;
  final String? errorMessage;

  const AiFusionState({
    this.isLoading = false,
    this.isMutating = false,
    this.triageCards = const [],
    this.dnaRules = const [],
    this.infoMessage,
    this.errorMessage,
  });

  AiFusionState copyWith({
    bool? isLoading,
    bool? isMutating,
    List<AiFridayTriageCardData>? triageCards,
    List<AiCoachDnaRuleItem>? dnaRules,
    String? infoMessage,
    String? errorMessage,
    bool clearMessages = false,
  }) =>
      AiFusionState(
        isLoading: isLoading ?? this.isLoading,
        isMutating: isMutating ?? this.isMutating,
        triageCards: triageCards ?? this.triageCards,
        dnaRules: dnaRules ?? this.dnaRules,
        infoMessage: clearMessages ? null : (infoMessage ?? this.infoMessage),
        errorMessage:
            clearMessages ? null : (errorMessage ?? this.errorMessage),
      );
}

class AiFusionCubit extends Cubit<AiFusionState> {
  final AiFusionService _service;

  AiFusionCubit(this._service) : super(const AiFusionState());

  Future<void> loadAll({
    required String coachId,
    required List<Map<String, String>> trainees,
  }) async {
    if (state.isLoading) return;
    emit(state.copyWith(isLoading: true, clearMessages: true));

    final triageFuture = _service.loadFridayTriageDeck(
      coachId: coachId,
      trainees: trainees,
    );
    final dnaFuture = _service.listCoachDnaRules(coachId: coachId);

    final triageRes = await triageFuture;
    final dnaRes = await dnaFuture;
    if (isClosed) return;

    emit(state.copyWith(
      isLoading: false,
      triageCards: triageRes is AiSuccess<List<AiFridayTriageCardData>>
          ? triageRes.data
          : state.triageCards,
      dnaRules: dnaRes is AiSuccess<List<AiCoachDnaRuleItem>>
          ? dnaRes.data
          : state.dnaRules,
      errorMessage: triageRes is AiFailure<List<AiFridayTriageCardData>>
          ? triageRes.message
          : (dnaRes is AiFailure<List<AiCoachDnaRuleItem>>
              ? dnaRes.message
              : null),
    ));
  }

  Future<void> addManualRule({
    required String coachId,
    required String category,
    required String text,
  }) async {
    if (state.isMutating || text.trim().length < 5) return;
    emit(state.copyWith(isMutating: true, clearMessages: true));
    final res = await _service.addCoachDnaRule(
      coachId: coachId,
      category: category,
      ruleText: text.trim(),
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          isMutating: false,
          dnaRules: [data, ...state.dnaRules],
          infoMessage: 'تم حفظ القاعدة في بصمتك التدريبية الدائمة.',
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }

  Future<void> decideProposedRule({
    required String coachId,
    required String ruleId,
    required bool approve,
  }) async {
    if (state.isMutating) return;
    emit(state.copyWith(isMutating: true, clearMessages: true));
    final res = await _service.decideProposedRule(
      coachId: coachId,
      ruleId: ruleId,
      approve: approve,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess():
        final updated = approve
            ? state.dnaRules
                .map(
                  (r) => r.id == ruleId
                      ? AiCoachDnaRuleItem(
                          id: r.id,
                          category: r.category,
                          ruleText: r.ruleText,
                          source: r.source,
                          evidenceCount: r.evidenceCount,
                          status: 'active',
                        )
                      : r,
                )
                .toList()
            : state.dnaRules.where((r) => r.id != ruleId).toList();
        emit(state.copyWith(
          isMutating: false,
          dnaRules: updated,
          infoMessage:
              approve ? 'تم اعتماد القاعدة المستنتجة في بصمتك.' : 'تم تجاهل الاقتراح.',
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }

  Future<void> resolveRequest({
    required String coachId,
    required String requestId,
    required bool approved,
    required List<Map<String, String>> trainees,
  }) async {
    if (state.isMutating) return;
    emit(state.copyWith(isMutating: true, clearMessages: true));
    final res = await _service.resolveChangeRequest(
      coachId: coachId,
      requestId: requestId,
      approved: approved,
    );
    if (isClosed) return;
    switch (res) {
      case AiSuccess():
        emit(state.copyWith(
          isMutating: false,
          infoMessage: approved ? 'تمت الموافقة على الطلب.' : 'تم رفض الطلب.',
        ));
        await loadAll(coachId: coachId, trainees: trainees);
      case AiFailure(:final message):
        emit(state.copyWith(isMutating: false, errorMessage: message));
    }
  }
}
