import 'package:flutter/foundation.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

/// Immutable coach guidance note pinned directly inside a trainee's Athletic Record.
@immutable
class CoachRecordNoteModel {
  final String id;
  final String traineeId;
  final String? coachId;
  final String note;
  final String category; // 'general' | 'workout' | 'diet' | 'recovery' | 'praise'
  final DateTime createdAt;
  final bool isSynced;

  const CoachRecordNoteModel({
    required this.id,
    required this.traineeId,
    this.coachId,
    required this.note,
    this.category = 'general',
    required this.createdAt,
    this.isSynced = true,
  });

  String get categoryLabelAr {
    switch (category) {
      case 'workout':
        return safeTr('record.catWorkout', fallback: 'توجيه تمرين');
      case 'diet':
        return safeTr('record.catDiet', fallback: 'توجيه تغذية');
      case 'recovery':
        return safeTr('record.catRecovery', fallback: 'استشفاء ونوم');
      case 'praise':
        return safeTr('record.catPraise', fallback: 'إشادة وتشجيع');
      default:
        return safeTr('record.catGeneral', fallback: 'ملاحظة عامة');
    }
  }

  String get categoryEmoji {
    switch (category) {
      case 'workout':
        return '🏋️';
      case 'diet':
        return '🥗';
      case 'recovery':
        return '😴';
      case 'praise':
        return '🏆';
      default:
        return '💬';
    }
  }

  factory CoachRecordNoteModel.fromJson(Map<String, dynamic> json) {
    return CoachRecordNoteModel(
      id: json['id']?.toString() ?? '',
      traineeId: json['trainee_id']?.toString() ?? '',
      coachId: json['coach_id']?.toString(),
      note: json['note']?.toString() ?? '',
      category: json['category']?.toString() ?? 'general',
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
      isSynced: json['is_synced'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'trainee_id': traineeId,
      'coach_id': coachId,
      'note': note,
      'category': category,
      'created_at': createdAt.toUtc().toIso8601String(),
      'is_synced': isSynced,
    };
  }

  Map<String, dynamic> toSupabaseInsert() {
    return {
      if (_isValidUuid(id)) 'id': id,
      'trainee_id': traineeId,
      if (coachId != null && coachId!.isNotEmpty) 'coach_id': coachId,
      'note': note,
      'category': category,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  static bool _isValidUuid(String value) {
    final reg = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    return reg.hasMatch(value);
  }

  CoachRecordNoteModel copyWith({
    String? id,
    String? traineeId,
    String? coachId,
    String? note,
    String? category,
    DateTime? createdAt,
    bool? isSynced,
  }) {
    return CoachRecordNoteModel(
      id: id ?? this.id,
      traineeId: traineeId ?? this.traineeId,
      coachId: coachId ?? this.coachId,
      note: note ?? this.note,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
