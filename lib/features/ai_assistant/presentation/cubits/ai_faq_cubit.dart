import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

class AiFaqState {
  final bool isLoading;
  final bool isSaving;
  final List<AiFaqItem> items;
  final String? errorMessage;
  final String? successMessage;

  const AiFaqState({
    this.isLoading = false,
    this.isSaving = false,
    this.items = const [],
    this.errorMessage,
    this.successMessage,
  });

  AiFaqState copyWith({
    bool? isLoading,
    bool? isSaving,
    List<AiFaqItem>? items,
    String? errorMessage,
    String? successMessage,
    bool clearMessages = false,
  }) =>
      AiFaqState(
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
        items: items ?? this.items,
        errorMessage:
            clearMessages ? null : (errorMessage ?? this.errorMessage),
        successMessage:
            clearMessages ? null : (successMessage ?? this.successMessage),
      );
}

class AiFaqCubit extends Cubit<AiFaqState> {
  final AiAssistantRepository _repo;

  AiFaqCubit(this._repo) : super(const AiFaqState());

  Future<void> load({required String coachId}) async {
    if (state.isLoading) return;
    emit(state.copyWith(isLoading: true, clearMessages: true));
    final res = await _repo.listFaqs(coachId: coachId);
    if (isClosed) return;
    switch (res) {
      case AiSuccess(:final data):
        emit(state.copyWith(isLoading: false, items: data));
      case AiFailure(:final message):
        emit(state.copyWith(isLoading: false, errorMessage: message));
    }
  }

  Future<bool> saveFaq({
    String? id,
    required String coachId,
    required String question,
    required String answer,
  }) async {
    if (state.isSaving) return false;
    emit(state.copyWith(isSaving: true, clearMessages: true));
    final res = await _repo.upsertFaq(
      id: id,
      coachId: coachId,
      question: question,
      answer: answer,
    );
    if (isClosed) return false;
    switch (res) {
      case AiSuccess(:final data):
        final updated = id == null
            ? [data, ...state.items]
            : state.items.map((e) => e.id == data.id ? data : e).toList();
        emit(state.copyWith(
          isSaving: false,
          items: updated,
          successMessage: 'تم حفظ الإجابة المعتمدة بنجاح.',
        ));
        return true;
      case AiFailure(:final message):
        emit(state.copyWith(isSaving: false, errorMessage: message));
        return false;
    }
  }

  Future<void> removeFaq({required String id, required String coachId}) async {
    if (state.isSaving) return;
    emit(state.copyWith(isSaving: true, clearMessages: true));
    final res = await _repo.deleteFaq(id: id, coachId: coachId);
    if (isClosed) return;
    switch (res) {
      case AiSuccess():
        emit(state.copyWith(
          isSaving: false,
          items: state.items.where((e) => e.id != id).toList(),
        ));
      case AiFailure(:final message):
        emit(state.copyWith(isSaving: false, errorMessage: message));
    }
  }

  Future<bool> scheduleReminder({
    required String coachId,
    required String traineeId,
    required AiReminderType type,
    required String title,
    required String body,
    required DateTime scheduledFor,
  }) async {
    if (state.isSaving) return false;
    emit(state.copyWith(isSaving: true, clearMessages: true));
    final res = await _repo.scheduleReminder(
      coachId: coachId,
      traineeId: traineeId,
      type: type,
      title: title,
      body: body,
      scheduledFor: scheduledFor,
    );
    if (isClosed) return false;
    switch (res) {
      case AiSuccess():
        emit(state.copyWith(
          isSaving: false,
          successMessage: 'تم جدولة التذكير بنجاح.',
        ));
        return true;
      case AiFailure(:final message):
        emit(state.copyWith(isSaving: false, errorMessage: message));
        return false;
    }
  }
}
