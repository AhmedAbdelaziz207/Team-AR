import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/logic/athletic_record_state.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/models/coach_record_note_model.dart';
import 'package:team_ar/features/athletic_record/repos/athletic_record_repository.dart';

class AthleticRecordCubit extends Cubit<AthleticRecordState> {
  final AthleticRecordRepository _repository;

  AthleticRecordCubit(this._repository) : super(const AthleticRecordInitial());

  String? _traineeId;
  String _traineeName = safeTr('common.trainee', fallback: 'المتدرب');
  int? _heightCm;
  double? _initialWeightKg;
  String? _goal;
  bool _includeLocalFoodScanner = false;

  Future<void> loadRecord({
    required String traineeId,
    required String traineeName,
    int? heightCm,
    double? initialWeightKg,
    String? goal,
    bool includeLocalFoodScanner = false,
    bool showLoader = true,
  }) async {
    if (traineeId.trim().isEmpty) {
      emit(
        AthleticRecordError(
          safeTr(
            'record.missingTraineeId',
            fallback: 'تعذر تحديد معرّف المتدرب لعرض السجل',
          ),
        ),
      );
      return;
    }

    _traineeId = traineeId.trim();
    _traineeName = traineeName;
    _heightCm = heightCm;
    _initialWeightKg = initialWeightKg;
    _goal = goal;
    _includeLocalFoodScanner = includeLocalFoodScanner;

    final prevSelected = state is AthleticRecordLoaded
        ? (state as AthleticRecordLoaded).selectedExerciseName
        : null;

    if (showLoader && state is! AthleticRecordLoaded) {
      emit(const AthleticRecordLoading());
    }

    try {
      final summary = await _repository.loadSummary(
        traineeId: _traineeId!,
        traineeName: _traineeName,
        heightCm: _heightCm,
        initialWeightKg: _initialWeightKg,
        goal: _goal,
        includeLocalFoodScanner: _includeLocalFoodScanner,
      );
      if (isClosed) return;

      final selected = (prevSelected != null &&
              summary.personalRecords.any((p) => p.exerciseName == prevSelected))
          ? prevSelected
          : (summary.personalRecords.isNotEmpty
              ? summary.personalRecords.first.exerciseName
              : null);

      emit(
        AthleticRecordLoaded(
          summary: summary,
          selectedExerciseName: selected,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      if (state is AthleticRecordLoaded) {
        emit(
          (state as AthleticRecordLoaded).copyWith(
            isSaving: false,
            toastMessage: safeTr(
              'record.offlineRefreshToast',
              fallback: 'تعذر تحديث السجل الآن، يتم عرض البيانات المحفوظة',
            ),
          ),
        );
      } else {
        emit(
          AthleticRecordError(
            safeTr(
              'record.loadRecordError',
              fallback: 'حدث خطأ أثناء تحميل السجل الرياضي',
            ),
          ),
        );
      }
    }
  }

  Future<void> refresh() async {
    if (_traineeId == null) return;
    await loadRecord(
      traineeId: _traineeId!,
      traineeName: _traineeName,
      heightCm: _heightCm,
      initialWeightKg: _initialWeightKg,
      goal: _goal,
      includeLocalFoodScanner: _includeLocalFoodScanner,
      showLoader: false,
    );
  }

  void selectExercise(String name) {
    final current = state;
    if (current is AthleticRecordLoaded) {
      emit(current.copyWith(selectedExerciseName: name, clearToast: true));
    }
  }

  void clearToast() {
    final current = state;
    if (current is AthleticRecordLoaded && current.toastMessage != null) {
      emit(current.copyWith(clearToast: true));
    }
  }

  Future<bool> saveBodyCheckin(BodyCheckinModel checkin) async {
    final current = state;
    if (current is AthleticRecordLoaded && current.isSaving) return false;
    if (current is AthleticRecordLoaded) {
      emit(current.copyWith(isSaving: true, clearToast: true));
    }

    try {
      final saved = await _repository.saveBodyCheckin(checkin);
      await refresh();
      if (isClosed) return true;
      final latest = state;
      if (latest is AthleticRecordLoaded) {
        emit(
          latest.copyWith(
            isSaving: false,
            toastMessage: saved.isSynced
                ? safeTr(
                    'record.checkinSavedSynced',
                    fallback: 'تم حفظ قياسات اليوم ومزامنتها ✅',
                  )
                : safeTr(
                    'record.checkinSavedLocal',
                    fallback:
                        'تم الحفظ محلياً (سيُرفع تلقائياً عند توفر الاتصال)',
                  ),
          ),
        );
      }
      return true;
    } catch (_) {
      if (isClosed) return false;
      final latest = state;
      if (latest is AthleticRecordLoaded) {
        emit(
          latest.copyWith(
            isSaving: false,
            toastMessage: safeTr(
              'record.checkinSaveError',
              fallback: 'تعذر حفظ القياسات، حاول مرة أخرى',
            ),
          ),
        );
      }
      return false;
    }
  }

  Future<void> deleteBodyCheckin(String checkinId) async {
    final id = _traineeId;
    if (id == null) return;
    final current = state;
    if (current is AthleticRecordLoaded) {
      emit(current.copyWith(isSaving: true, clearToast: true));
    }
    await _repository.deleteBodyCheckin(id, checkinId);
    await refresh();
    if (isClosed) return;
    final latest = state;
    if (latest is AthleticRecordLoaded) {
      emit(
        latest.copyWith(
          isSaving: false,
          toastMessage: safeTr('record.checkinDeleted', fallback: 'تم حذف القراءة'),
        ),
      );
    }
  }

  Future<bool> addCoachNote({
    required String note,
    required String category,
    String? coachId,
  }) async {
    final id = _traineeId;
    if (id == null || note.trim().isEmpty) return false;
    final current = state;
    if (current is AthleticRecordLoaded && current.isSaving) return false;
    if (current is AthleticRecordLoaded) {
      emit(current.copyWith(isSaving: true, clearToast: true));
    }

    try {
      final model = CoachRecordNoteModel(
        id: 'local_note_${DateTime.now().microsecondsSinceEpoch}',
        traineeId: id,
        coachId: coachId,
        note: note.trim(),
        category: category,
        createdAt: DateTime.now(),
        isSynced: false,
      );
      final saved = await _repository.saveCoachNote(model);
      await refresh();
      if (isClosed) return true;
      final latest = state;
      if (latest is AthleticRecordLoaded) {
        emit(
          latest.copyWith(
            isSaving: false,
            toastMessage: saved.isSynced
                ? safeTr(
                    'record.noteAddedSynced',
                    fallback: 'تم إضافة التوجيه في سجل المتدرب ✅',
                  )
                : safeTr(
                    'record.noteAddedLocal',
                    fallback: 'تم حفظ التوجيه محلياً وسيتم مزامنته',
                  ),
          ),
        );
      }
      return true;
    } catch (_) {
      if (isClosed) return false;
      final latest = state;
      if (latest is AthleticRecordLoaded) {
        emit(
          latest.copyWith(
            isSaving: false,
            toastMessage: safeTr(
              'record.noteSaveError',
              fallback: 'تعذر حفظ الملاحظة حالياً',
            ),
          ),
        );
      }
      return false;
    }
  }

  Future<void> deleteCoachNote(String noteId) async {
    final id = _traineeId;
    if (id == null) return;
    await _repository.deleteCoachNote(id, noteId);
    await refresh();
    if (isClosed) return;
    final latest = state;
    if (latest is AthleticRecordLoaded) {
      emit(
        latest.copyWith(
          toastMessage: safeTr('record.noteDeleted', fallback: 'تم حذف الملاحظة'),
        ),
      );
    }
  }
}
