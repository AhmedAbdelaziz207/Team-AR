import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

sealed class AiHubState {
  const AiHubState();
}

final class AiHubDataState extends AiHubState {
  final List<AiChatEntry> messages;
  final List<AiTraineeLookupMatch> lookupMatches;
  final bool isSending;
  final bool isSearching;
  final bool faqMode;
  final String? errorMessage;

  const AiHubDataState({
    this.messages = const [],
    this.lookupMatches = const [],
    this.isSending = false,
    this.isSearching = false,
    this.faqMode = false,
    this.errorMessage,
  });

  AiHubDataState copyWith({
    List<AiChatEntry>? messages,
    List<AiTraineeLookupMatch>? lookupMatches,
    bool? isSending,
    bool? isSearching,
    bool? faqMode,
    String? errorMessage,
    bool clearError = false,
  }) =>
      AiHubDataState(
        messages: messages ?? this.messages,
        lookupMatches: lookupMatches ?? this.lookupMatches,
        isSending: isSending ?? this.isSending,
        isSearching: isSearching ?? this.isSearching,
        faqMode: faqMode ?? this.faqMode,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class AiHubCubit extends Cubit<AiHubDataState> {
  final AiAssistantRepository _repo;

  AiHubCubit(this._repo) : super(const AiHubDataState());

  void toggleFaqMode(bool enabled) =>
      emit(state.copyWith(faqMode: enabled, clearError: true));

  void clearLookupMatches() => emit(state.copyWith(lookupMatches: const []));

  Future<void> sendMessage({
    required String userId,
    required String coachId,
    required String text,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty || state.isSending) return;

    final userEntry = AiChatEntry(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      isUser: true,
      text: clean,
      createdAt: DateTime.now(),
    );

    emit(state.copyWith(
      messages: [...state.messages, userEntry],
      isSending: true,
      clearError: true,
    ));

    final result = await _repo.sendChat(
      userId: userId,
      coachId: coachId,
      message: clean,
      mode: state.faqMode ? 'faq' : 'chat',
    );
    if (isClosed) return;

    switch (result) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          messages: [...state.messages, data],
          isSending: false,
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isSending: false, errorMessage: message));
    }
  }

  Future<void> lookupTrainee({
    required String userId,
    required String query,
    required List<Map<String, String>> trainees,
  }) async {
    final clean = query.trim();
    if (clean.isEmpty || state.isSearching) return;
    emit(state.copyWith(isSearching: true, clearError: true));

    final result = await _repo.lookupTraineeByName(
      userId: userId,
      query: clean,
      trainees: trainees,
    );
    if (isClosed) return;

    switch (result) {
      case AiSuccess(:final data):
        emit(state.copyWith(
          isSearching: false,
          lookupMatches: data,
          errorMessage: data.isEmpty ? 'مفيش متدرب بالاسم ده' : null,
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isSearching: false, errorMessage: message));
    }
  }

  Future<void> sendFeedback({
    required String userId,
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
