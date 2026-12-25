import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';

sealed class AthleticRecordState {
  const AthleticRecordState();
}

final class AthleticRecordInitial extends AthleticRecordState {
  const AthleticRecordInitial();
}

final class AthleticRecordLoading extends AthleticRecordState {
  const AthleticRecordLoading();
}

final class AthleticRecordLoaded extends AthleticRecordState {
  final AthleticRecordSummary summary;
  final String? selectedExerciseName;
  final bool isSaving;
  final String? toastMessage;

  const AthleticRecordLoaded({
    required this.summary,
    this.selectedExerciseName,
    this.isSaving = false,
    this.toastMessage,
  });

  AthleticRecordLoaded copyWith({
    AthleticRecordSummary? summary,
    String? selectedExerciseName,
    bool? isSaving,
    String? toastMessage,
    bool clearToast = false,
  }) {
    return AthleticRecordLoaded(
      summary: summary ?? this.summary,
      selectedExerciseName: selectedExerciseName ?? this.selectedExerciseName,
      isSaving: isSaving ?? this.isSaving,
      toastMessage: clearToast ? null : (toastMessage ?? this.toastMessage),
    );
  }
}

final class AthleticRecordError extends AthleticRecordState {
  final String message;

  const AthleticRecordError(this.message);
}
