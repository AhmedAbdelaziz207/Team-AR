import 'package:flutter/foundation.dart';

/// Immutable record of a trainee's body measurements, daily recovery,
/// hydration, energy, and pain/injury status.
@immutable
class BodyCheckinModel {
  final String id;
  final String traineeId;
  final DateTime recordedAt;
  final String dateKey;
  final double? weightKg;
  final double? bodyFatPct;
  final double? waistCm;
  final double? chestCm;
  final double? armCm;
  final double? thighCm;
  final double? waterLiters;
  final double? sleepHours;
  final int? steps;
  final int? energyLevel; // 1..5
  final int? moodLevel; // 1..5
  final bool painFlag;
  final String? painNote;
  final String? notes;
  final bool isSynced;

  const BodyCheckinModel({
    required this.id,
    required this.traineeId,
    required this.recordedAt,
    required this.dateKey,
    this.weightKg,
    this.bodyFatPct,
    this.waistCm,
    this.chestCm,
    this.armCm,
    this.thighCm,
    this.waterLiters,
    this.sleepHours,
    this.steps,
    this.energyLevel,
    this.moodLevel,
    this.painFlag = false,
    this.painNote,
    this.notes,
    this.isSynced = true,
  });

  static double? _toDouble(Object? raw) => (raw as num?)?.toDouble();

  static int? _toInt(Object? raw) => (raw as num?)?.toInt();

  /// Computes Body Mass Index (BMI) when [heightCm] > 0 and [weightKg] > 0.
  double? computeBmi(int? heightCm) {
    if (weightKg == null || weightKg! <= 0 || heightCm == null || heightCm <= 0) {
      return null;
    }
    final heightMeters = heightCm / 100.0;
    return weightKg! / (heightMeters * heightMeters);
  }

  factory BodyCheckinModel.fromJson(Map<String, dynamic> json) {
    final recorded =
        DateTime.tryParse(json['recorded_at']?.toString() ?? '')?.toLocal() ??
            DateTime.now();
    final key = (json['date_key']?.toString() ?? '').trim().isNotEmpty
        ? json['date_key'].toString()
        : '${recorded.year}-${recorded.month.toString().padLeft(2, '0')}-${recorded.day.toString().padLeft(2, '0')}';

    return BodyCheckinModel(
      id: json['id']?.toString() ?? '',
      traineeId: json['trainee_id']?.toString() ?? '',
      recordedAt: recorded,
      dateKey: key,
      weightKg: _toDouble(json['weight_kg']),
      bodyFatPct: _toDouble(json['body_fat_pct']),
      waistCm: _toDouble(json['waist_cm']),
      chestCm: _toDouble(json['chest_cm']),
      armCm: _toDouble(json['arm_cm']),
      thighCm: _toDouble(json['thigh_cm']),
      waterLiters: _toDouble(json['water_liters']),
      sleepHours: _toDouble(json['sleep_hours']),
      steps: _toInt(json['steps']),
      energyLevel: _toInt(json['energy_level']),
      moodLevel: _toInt(json['mood_level']),
      painFlag: json['pain_flag'] == true,
      painNote: json['pain_note']?.toString(),
      notes: json['notes']?.toString(),
      isSynced: json['is_synced'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'trainee_id': traineeId,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      'date_key': dateKey,
      'weight_kg': weightKg,
      'body_fat_pct': bodyFatPct,
      'waist_cm': waistCm,
      'chest_cm': chestCm,
      'arm_cm': armCm,
      'thigh_cm': thighCm,
      'water_liters': waterLiters,
      'sleep_hours': sleepHours,
      'steps': steps,
      'energy_level': energyLevel,
      'mood_level': moodLevel,
      'pain_flag': painFlag,
      'pain_note': painNote,
      'notes': notes,
      'is_synced': isSynced,
    };
  }

  /// Serializes only columns matching `public.trainee_body_checkins`.
  Map<String, dynamic> toSupabaseInsert() {
    return {
      if (_isValidUuid(id)) 'id': id,
      'trainee_id': traineeId,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      'date_key': dateKey,
      'weight_kg': weightKg,
      'body_fat_pct': bodyFatPct,
      'waist_cm': waistCm,
      'chest_cm': chestCm,
      'arm_cm': armCm,
      'thigh_cm': thighCm,
      'water_liters': waterLiters,
      'sleep_hours': sleepHours,
      'steps': steps,
      'energy_level': energyLevel,
      'mood_level': moodLevel,
      'pain_flag': painFlag,
      'pain_note': painNote,
      'notes': notes,
    };
  }

  static bool _isValidUuid(String value) {
    final reg = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    return reg.hasMatch(value);
  }

  BodyCheckinModel copyWith({
    String? id,
    String? traineeId,
    DateTime? recordedAt,
    String? dateKey,
    double? weightKg,
    double? bodyFatPct,
    double? waistCm,
    double? chestCm,
    double? armCm,
    double? thighCm,
    double? waterLiters,
    double? sleepHours,
    int? steps,
    int? energyLevel,
    int? moodLevel,
    bool? painFlag,
    String? painNote,
    String? notes,
    bool? isSynced,
  }) {
    return BodyCheckinModel(
      id: id ?? this.id,
      traineeId: traineeId ?? this.traineeId,
      recordedAt: recordedAt ?? this.recordedAt,
      dateKey: dateKey ?? this.dateKey,
      weightKg: weightKg ?? this.weightKg,
      bodyFatPct: bodyFatPct ?? this.bodyFatPct,
      waistCm: waistCm ?? this.waistCm,
      chestCm: chestCm ?? this.chestCm,
      armCm: armCm ?? this.armCm,
      thighCm: thighCm ?? this.thighCm,
      waterLiters: waterLiters ?? this.waterLiters,
      sleepHours: sleepHours ?? this.sleepHours,
      steps: steps ?? this.steps,
      energyLevel: energyLevel ?? this.energyLevel,
      moodLevel: moodLevel ?? this.moodLevel,
      painFlag: painFlag ?? this.painFlag,
      painNote: painNote ?? this.painNote,
      notes: notes ?? this.notes,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
