import 'exercise_model.dart';

class WorkoutModel {
  static const String restDayToken = '__REST_DAY__';
  static const String restNotePrefix = '__REST_NOTE__:';

  final String id;
  final String coachId;
  final String traineeId;
  final String title;
  final List<String> targetMuscles;
  final String? pdfAttachmentUrl;
  final String? introVideoUrl;
  final String? scheduledDate;
  final String? dayOfWeek;
  final DateTime createdAt;
  final List<ExerciseModel> exercises;
  final bool isRestDay;
  final String? restDayNotes;

  const WorkoutModel({
    required this.id,
    required this.coachId,
    required this.traineeId,
    required this.title,
    this.targetMuscles = const [],
    this.pdfAttachmentUrl,
    this.introVideoUrl,
    this.scheduledDate,
    this.dayOfWeek,
    required this.createdAt,
    this.exercises = const [],
    this.isRestDay = false,
    this.restDayNotes,
  });

  factory WorkoutModel.fromJson(Map<String, dynamic> json,
      {List<ExerciseModel> exercises = const []}) {
    final List<String> rawMuscles = json['target_muscles'] != null
        ? List<String>.from(json['target_muscles'])
        : const [];

    bool parsedIsRest = json['is_rest_day'] == true;
    String? parsedRestNotes = json['rest_day_notes']?.toString();
    final List<String> cleanMuscles = [];

    for (final token in rawMuscles) {
      final trimmed = token.trim();
      if (trimmed == restDayToken) {
        parsedIsRest = true;
      } else if (trimmed.startsWith(restNotePrefix)) {
        final note = trimmed.substring(restNotePrefix.length).trim();
        if (note.isNotEmpty) {
          parsedRestNotes ??= note;
        }
      } else if (trimmed.isNotEmpty) {
        cleanMuscles.add(trimmed);
      }
    }

    List<ExerciseModel> resolvedExercises = exercises;
    if (resolvedExercises.isEmpty && json['exercises'] is List) {
      resolvedExercises = (json['exercises'] as List)
          .whereType<Map>()
          .map((e) => ExerciseModel.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    }

    return WorkoutModel(
      id: json['id']?.toString() ?? '',
      coachId: json['coach_id']?.toString() ?? '',
      traineeId: json['trainee_id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Push Day',
      targetMuscles: cleanMuscles,
      pdfAttachmentUrl: json['pdf_attachment_url']?.toString(),
      introVideoUrl: json['intro_video_url']?.toString(),
      scheduledDate: json['scheduled_date']?.toString(),
      dayOfWeek: json['day_of_week']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      exercises: resolvedExercises,
      isRestDay: parsedIsRest,
      restDayNotes: parsedRestNotes,
    );
  }

  /// Serializes this workout including nested [exercises] for local caching.
  Map<String, dynamic> toCacheJson() {
    final map = toJson();
    map['exercises'] = exercises.map((e) => e.toJson()).toList();
    return map;
  }

  Map<String, dynamic> toJson() {
    final encodedMuscles = <String>[
      if (isRestDay) restDayToken,
      if (isRestDay && restDayNotes != null && restDayNotes!.trim().isNotEmpty)
        '$restNotePrefix${restDayNotes!.trim()}',
      ...targetMuscles,
    ];
    final map = <String, dynamic>{
      'coach_id': coachId,
      'trainee_id': traineeId,
      'title': title,
      'target_muscles': encodedMuscles,
      'pdf_attachment_url': pdfAttachmentUrl,
      'intro_video_url': introVideoUrl,
      'scheduled_date': scheduledDate,
      'day_of_week': dayOfWeek,
      'created_at': createdAt.toIso8601String(),
    };
    if (id.isNotEmpty) {
      map['id'] = id;
    }
    return map;
  }

  WorkoutModel copyWith({
    String? id,
    String? coachId,
    String? traineeId,
    String? title,
    List<String>? targetMuscles,
    String? pdfAttachmentUrl,
    String? introVideoUrl,
    String? scheduledDate,
    String? dayOfWeek,
    DateTime? createdAt,
    List<ExerciseModel>? exercises,
    bool? isRestDay,
    String? restDayNotes,
  }) {
    return WorkoutModel(
      id: id ?? this.id,
      coachId: coachId ?? this.coachId,
      traineeId: traineeId ?? this.traineeId,
      title: title ?? this.title,
      targetMuscles: targetMuscles ?? this.targetMuscles,
      pdfAttachmentUrl: pdfAttachmentUrl ?? this.pdfAttachmentUrl,
      introVideoUrl: introVideoUrl ?? this.introVideoUrl,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      createdAt: createdAt ?? this.createdAt,
      exercises: exercises ?? this.exercises,
      isRestDay: isRestDay ?? this.isRestDay,
      restDayNotes: restDayNotes ?? this.restDayNotes,
    );
  }
}

class SmartWorkoutResult {
  final bool isRecoveryMode;
  final WorkoutModel?
      activeWorkout; // التمرين الفعال أو تمرين الغد في حال الاستشفاء
  final Duration? remainingCooldown; // المدة المتبقية لانتهاء الاستشفاء
  final DateTime? lastWorkoutFinishedAt; // متى أنهى المتدرب آخر تمرين
  final int
      currentDayIndex; // ترتيب اليوم التدريبي (0: اليوم الأول، 1: الثاني...)
  final int totalDaysCount; // إجمالي أيام الجدول المسندة
  final List<WorkoutModel>
      allAssignedWorkouts; // كامل أيام الأسبوع للمدرب أو للاستعراض
  final bool isFromCache;

  const SmartWorkoutResult({
    required this.isRecoveryMode,
    this.activeWorkout,
    this.remainingCooldown,
    this.lastWorkoutFinishedAt,
    this.currentDayIndex = 0,
    this.totalDaysCount = 0,
    this.allAssignedWorkouts = const [],
    this.isFromCache = false,
  });
}
