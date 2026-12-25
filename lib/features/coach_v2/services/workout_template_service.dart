import 'dart:convert';
import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';

class ExerciseTemplateItem {
  final String name;
  final String technicalTip;
  final int targetSets;
  final String targetRepsRange;
  final int restSeconds;
  final int rir;
  final String tempo;
  final String? videoUrl;

  const ExerciseTemplateItem({
    required this.name,
    required this.technicalTip,
    required this.targetSets,
    required this.targetRepsRange,
    required this.restSeconds,
    required this.rir,
    required this.tempo,
    this.videoUrl,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'technicalTip': technicalTip,
        'targetSets': targetSets,
        'targetRepsRange': targetRepsRange,
        'restSeconds': restSeconds,
        'rir': rir,
        'tempo': tempo,
        if (videoUrl != null) 'videoUrl': videoUrl,
      };

  factory ExerciseTemplateItem.fromJson(Map<String, dynamic> json) =>
      ExerciseTemplateItem(
        name: json['name'] as String? ?? 'تمرين',
        technicalTip: json['technicalTip'] as String? ?? '',
        targetSets: json['targetSets'] as int? ?? 3,
        targetRepsRange: json['targetRepsRange'] as String? ?? '8-10',
        restSeconds: json['restSeconds'] as int? ?? 90,
        rir: json['rir'] as int? ?? 2,
        tempo: json['tempo'] as String? ?? '2-0-1-0',
        videoUrl: json['videoUrl'] as String?,
      );
}

class WorkoutTemplateModel {
  final String id;
  final String title;
  final List<String> targetMuscles;
  final String? introVideoUrl;
  final String? pdfAttachmentUrl;
  final List<ExerciseTemplateItem> exercises;
  final bool isCustom;
  final bool isSyncedToCloud;

  const WorkoutTemplateModel({
    required this.id,
    required this.title,
    required this.targetMuscles,
    this.introVideoUrl,
    this.pdfAttachmentUrl,
    required this.exercises,
    this.isCustom = true,
    this.isSyncedToCloud = false,
  });

  WorkoutTemplateModel copyWith({
    String? id,
    String? title,
    List<String>? targetMuscles,
    String? introVideoUrl,
    String? pdfAttachmentUrl,
    List<ExerciseTemplateItem>? exercises,
    bool? isCustom,
    bool? isSyncedToCloud,
  }) =>
      WorkoutTemplateModel(
        id: id ?? this.id,
        title: title ?? this.title,
        targetMuscles: targetMuscles ?? this.targetMuscles,
        introVideoUrl: introVideoUrl ?? this.introVideoUrl,
        pdfAttachmentUrl: pdfAttachmentUrl ?? this.pdfAttachmentUrl,
        exercises: exercises ?? this.exercises,
        isCustom: isCustom ?? this.isCustom,
        isSyncedToCloud: isSyncedToCloud ?? this.isSyncedToCloud,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'targetMuscles': targetMuscles,
        if (introVideoUrl != null) 'introVideoUrl': introVideoUrl,
        if (pdfAttachmentUrl != null) 'pdfAttachmentUrl': pdfAttachmentUrl,
        'exercises': exercises.map((e) => e.toJson()).toList(),
        'isCustom': isCustom,
        'isSyncedToCloud': isSyncedToCloud,
      };

  factory WorkoutTemplateModel.fromJson(Map<String, dynamic> json) =>
      WorkoutTemplateModel(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? 'جدول تدريبي',
        targetMuscles: json['targetMuscles'] != null
            ? List<String>.from(json['targetMuscles'] as List)
            : const [],
        introVideoUrl: json['introVideoUrl'] as String?,
        pdfAttachmentUrl: json['pdfAttachmentUrl'] as String?,
        exercises: json['exercises'] != null
            ? (json['exercises'] as List)
                .map((e) =>
                    ExerciseTemplateItem.fromJson(e as Map<String, dynamic>))
                .toList()
            : const [],
        isCustom: json['isCustom'] as bool? ?? true,
        isSyncedToCloud: json['isSyncedToCloud'] as bool? ?? false,
      );
}

class WorkoutTemplateService {
  static const String _prefTemplatesKey = 'coach_custom_workout_templates_v2';
  static const String _prefTemplatesLastUpdatedKey =
      'coach_templates_last_updated_v2';
  static const String _prefHiddenTemplatesKey = 'coach_hidden_templates_v2';
  static const String _prefPendingSyncKey = 'coach_pending_template_sync_v2';
  static const Duration _cacheTtl = Duration(minutes: 5);
  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// القوالب القياسية الافتراضية المعتمدة (تظهر دائماً لضمان عدم فراغ المكتبة)
  static final List<WorkoutTemplateModel> _defaultTemplates = [
    const WorkoutTemplateModel(
      id: 'default_push_day',
      title: 'جدول الدفع (Push Day - الصدر والكتف والترايسبس)',
      targetMuscles: ['الصدر', 'الكتف الأمامي والجانبي', 'الترايسبس'],
      isCustom: false,
      exercises: [
        ExerciseTemplateItem(
          name: 'دمبل تجميع عالي (Incline Dumbbell Press)',
          technicalTip:
              'زاوية البنش 30 درجة، النزول بتحكم كامل والصعود بانقباض عضلي',
          targetSets: 3,
          targetRepsRange: '8-10',
          restSeconds: 90,
          rir: 2,
          tempo: '3-1-1',
        ),
        ExerciseTemplateItem(
          name: 'بار فلات (Flat Barbell Bench Press)',
          technicalTip:
              'القبضة أوسع قليلاً من عرض الكتفين، لمس أسفل الصدر بتحكم',
          targetSets: 3,
          targetRepsRange: '8-10',
          restSeconds: 120,
          rir: 2,
          tempo: '3-1-1',
        ),
        ExerciseTemplateItem(
          name: 'متوازي (Chest Dips)',
          technicalTip: 'الميل للأمام قليلاً للتركيز على عضلات الصدر السفلية',
          targetSets: 3,
          targetRepsRange: '10-12',
          restSeconds: 90,
          rir: 2,
          tempo: '2-1-1',
        ),
        ExerciseTemplateItem(
          name: 'رفرفة كتف جانبي بالدمبل (Lateral Raises)',
          technicalTip:
              'رفع الذراعين بمستوى الكتف دون تأرجح، ثبات ثانية في القمة',
          targetSets: 4,
          targetRepsRange: '12-15',
          restSeconds: 60,
          rir: 1,
          tempo: '2-0-1',
        ),
        ExerciseTemplateItem(
          name: 'ترايسبس حبل (Triceps Rope Pushdown)',
          technicalTip:
              'تثبيت الكوعين بجانب الجسم وفتح الحبل عند النزول لأقصى انقباض',
          targetSets: 3,
          targetRepsRange: '12-15',
          restSeconds: 60,
          rir: 2,
          tempo: '2-0-1',
        ),
      ],
    ),
    const WorkoutTemplateModel(
      id: 'default_pull_day',
      title: 'جدول السحب (Pull Day - الظهر والبايسبس)',
      targetMuscles: ['عضلات الظهر', 'الكتف الخلفي', 'البايسبس'],
      isCustom: false,
      exercises: [
        ExerciseTemplateItem(
          name: 'سحب ظهر عالي واسع (Lat Pulldown)',
          technicalTip:
              'النزول لأعلى الصدر مع عصر عضلات الظهر، تجنب التأرجح بالظهر',
          targetSets: 3,
          targetRepsRange: '8-10',
          restSeconds: 90,
          rir: 2,
          tempo: '3-1-1',
        ),
        ExerciseTemplateItem(
          name: 'سحب أرضي ضيق (Seated Cable Row)',
          technicalTip:
              'الاستقامة مع سحب المقبض لأسفل البطن وإرجاع الأكتاف للخلف',
          targetSets: 3,
          targetRepsRange: '10-12',
          restSeconds: 90,
          rir: 2,
          tempo: '2-1-1',
        ),
        ExerciseTemplateItem(
          name: 'فيس بول للأكتاف الخلفية (Face Pulls)',
          technicalTip:
              'سحب الحبل باتجاه العينين مع تدوير اليدين للخارج لتفعيل الكتف الخلفي',
          targetSets: 3,
          targetRepsRange: '12-15',
          restSeconds: 60,
          rir: 2,
          tempo: '2-0-1',
        ),
        ExerciseTemplateItem(
          name: 'بايسبس بالبار (Barbell Biceps Curl)',
          technicalTip:
              'تثبيت الكوعين بجانب الجذع ورفع البار بتحكم كامل دون استغلال قوة الظهر',
          targetSets: 3,
          targetRepsRange: '10-12',
          restSeconds: 75,
          rir: 2,
          tempo: '2-1-1',
        ),
        ExerciseTemplateItem(
          name: 'هامر بالدمبل (Dumbbell Hammer Curls)',
          technicalTip: 'قبضة رأسية محايدة لتشغيل العضلة العضدية وعضلات الساعد',
          targetSets: 3,
          targetRepsRange: '10-12',
          restSeconds: 60,
          rir: 2,
          tempo: '2-0-1',
        ),
      ],
    ),
    const WorkoutTemplateModel(
      id: 'default_legs_day',
      title: 'جدول الأرجل (Legs Day - الأرجل والسمانة)',
      targetMuscles: ['الأرجل الأمامية والخلفية', 'السمانة'],
      isCustom: false,
      exercises: [
        ExerciseTemplateItem(
          name: 'باربل سكوات (Barbell Squat)',
          technicalTip:
              'النزول لعمق موازٍ للأرض مع الحفاظ على استقامة الظهر ووزن الجسم على الكعبين',
          targetSets: 4,
          targetRepsRange: '8-10',
          restSeconds: 120,
          rir: 2,
          tempo: '3-1-1',
        ),
        ExerciseTemplateItem(
          name: 'دفع أرجل على الجهاز (Leg Press)',
          technicalTip:
              'النزول بزاوية 90 درجة وعدم قفل الركبتين عند الصعود للحفاظ على المفاصل',
          targetSets: 3,
          targetRepsRange: '10-12',
          restSeconds: 90,
          rir: 2,
          tempo: '3-0-1',
        ),
        ExerciseTemplateItem(
          name: 'مرجحة أرجل خلفية (Lying Leg Curls)',
          technicalTip:
              'التركيز على انقباض الهامسترينج في القمة والنزول ببطء شديد',
          targetSets: 3,
          targetRepsRange: '12-15',
          restSeconds: 75,
          rir: 2,
          tempo: '3-1-1',
        ),
        ExerciseTemplateItem(
          name: 'طعن بالدمبل (Dumbbell Walking Lunges)',
          technicalTip:
              'خطوات واسعة مع نزول الركبة الخلفية قرب الأرض وثبات الجذع مستقيماً',
          targetSets: 3,
          targetRepsRange: '10-12 لكل رجل',
          restSeconds: 90,
          rir: 2,
          tempo: '2-0-1',
        ),
        ExerciseTemplateItem(
          name: 'سمانة واقف (Standing Calf Raise)',
          technicalTip:
              'إطالة كاملة للسمانة في الأسفل وثبات ثانيتين في أعلى نقطة',
          targetSets: 4,
          targetRepsRange: '15-20',
          restSeconds: 60,
          rir: 1,
          tempo: '2-2-1',
        ),
      ],
    ),
  ];

  /// جلب كافة القوالب بذكاء (Stale-While-Revalidate مع ضمان عدم فقدان القوالب المحلية)
  static Future<List<WorkoutTemplateModel>> getAllTemplates(
      {bool forceRefresh = false}) async {
    final lastUpdatedStr =
        await SharedPreferencesHelper.getString(_prefTemplatesLastUpdatedKey);
    DateTime? lastUpdated;
    if (lastUpdatedStr != null && lastUpdatedStr.isNotEmpty) {
      lastUpdated = DateTime.tryParse(lastUpdatedStr);
    }

    final bool isExpired = lastUpdated == null ||
        DateTime.now().difference(lastUpdated) > _cacheTtl;
    final bool shouldFetchCloud = forceRefresh || isExpired;

    List<WorkoutTemplateModel> customTemplates = await getCustomTemplatesOnly();

    if (shouldFetchCloud || customTemplates.isEmpty) {
      try {
        await syncPendingTemplates();
        customTemplates = await _saveAndReloadMergedCloudTemplates();
      } catch (e) {
        log('⚠️ [WorkoutTemplateService] Cloud template fetch fallback: $e');
        customTemplates = await getCustomTemplatesOnly();
      }
    }

    final List<WorkoutTemplateModel> result = List.from(customTemplates);
    final hiddenIds = await _getHiddenTemplateIds();

    for (final def in _defaultTemplates) {
      if (!hiddenIds.contains(def.id) &&
          !result.any((t) =>
              t.id == def.id ||
              t.title.trim().toLowerCase() == def.title.trim().toLowerCase())) {
        result.add(def);
      }
    }

    return result.where((t) => !hiddenIds.contains(t.id)).toList();
  }

  static Future<List<WorkoutTemplateModel>>
      _saveAndReloadMergedCloudTemplates() async {
    final localList = await getCustomTemplatesOnly();
    final cloudTemplates = await _fetchCloudTemplates();
    final hiddenIds = await _getHiddenTemplateIds();

    final Map<String, WorkoutTemplateModel> mergedMap = {};
    for (final ct in cloudTemplates) {
      if (!hiddenIds.contains(ct.id)) {
        mergedMap[ct.id] = ct;
      }
    }

    for (final local in localList) {
      final alreadyInCloud = mergedMap.containsKey(local.id) ||
          mergedMap.values.any((m) =>
              m.title.trim().toLowerCase() ==
              local.title.trim().toLowerCase());
      if (!alreadyInCloud) {
        mergedMap[local.id] = local;
      }
    }

    final merged = mergedMap.values.toList();
    if (merged.isNotEmpty || cloudTemplates.isNotEmpty) {
      await _persistCustomTemplates(merged);
      await SharedPreferencesHelper.setData(
        _prefTemplatesLastUpdatedKey,
        DateTime.now().toIso8601String(),
      );
    }
    return merged;
  }

  /// فحص ومزامنة القوالب المحلية غير المرفوعة مع Supabase
  static Future<int> migrateLocalTemplatesToCloud() => syncPendingTemplates();

  /// رفع أي قوالب محلية معلّقة (بسبب انقطاع الشبكة سابقاً) إلى Supabase
  static Future<int> syncPendingTemplates() async {
    try {
      final localTemplates = await getCustomTemplatesOnly();
      if (localTemplates.isEmpty) return 0;

      final pendingIds = await _getPendingSyncIds();
      final cloudTemplates = await _fetchCloudTemplates();
      final cloudById = {for (final c in cloudTemplates) c.id: c};
      final cloudByTitle = {
        for (final c in cloudTemplates) c.title.trim().toLowerCase(): c
      };

      int syncedCount = 0;
      bool modified = false;
      final List<WorkoutTemplateModel> updated = [];

      for (final tmpl in localTemplates) {
        final needsSync = !tmpl.isSyncedToCloud ||
            !_uuidPattern.hasMatch(tmpl.id) ||
            pendingIds.contains(tmpl.id);

        if (!needsSync) {
          updated.add(tmpl);
          continue;
        }

        final existingCloud = cloudById[tmpl.id] ??
            cloudByTitle[tmpl.title.trim().toLowerCase()];

        try {
          final target = existingCloud != null && !_uuidPattern.hasMatch(tmpl.id)
              ? tmpl.copyWith(id: existingCloud.id)
              : tmpl;
          final cloudId = await _syncTemplateToCloud(target);
          if (cloudId != null && cloudId.isNotEmpty) {
            updated.add(
              tmpl.copyWith(id: cloudId, isSyncedToCloud: true),
            );
            await _removePendingSyncIds({tmpl.id, cloudId});
            syncedCount++;
            modified = true;
            continue;
          }
        } catch (e) {
          log('⚠️ [WorkoutTemplateService] فشل مزامنة القالب "${tmpl.title}": $e');
        }

        updated.add(tmpl);
      }

      if (modified) {
        await _persistCustomTemplates(updated);
        await invalidateCache();
      }
      return syncedCount;
    } catch (e) {
      log('⚠️ [WorkoutTemplateService] خطأ مزامنة القوالب المعلقة: $e');
      return 0;
    }
  }

  /// إبطال كاش القوالب فورياً لإجبار الطلب القادم على الجلب من السيرفر
  static Future<void> invalidateCache() async {
    await SharedPreferencesHelper.remove(_prefTemplatesLastUpdatedKey);
  }

  /// حفظ أو تحديث قالب للمدرب محلياً أولاً ثم سحابياً مع قائمة انتظار تلقائية
  static Future<({WorkoutTemplateModel template, bool syncedToCloud})>
      saveCustomTemplate(WorkoutTemplateModel template) async {
    final bool wasDefaultTemplate = template.id.startsWith('default_');
    final String effectiveLocalId = wasDefaultTemplate
        ? 'custom_${DateTime.now().millisecondsSinceEpoch}'
        : template.id;

    // 1. حفظ محلي فوري قبل محاولة الشبكة حتى لا يضيع أي مجهود
    final localSaved = template.copyWith(
      id: effectiveLocalId,
      isCustom: true,
      isSyncedToCloud: false,
    );
    await _upsertLocalTemplate(localSaved);

    if (wasDefaultTemplate) {
      await _hideTemplateId(template.id);
    }

    // 2. مزامنة سحابية في Supabase للحصول على UUID حقيقي وحفظ التمارين دفعة واحدة
    try {
      final cloudId = await _syncTemplateToCloud(localSaved);
      if (cloudId != null && cloudId.isNotEmpty) {
        final synced = localSaved.copyWith(
          id: cloudId,
          isSyncedToCloud: true,
        );
        await _upsertLocalTemplate(
          synced,
          replaceOldId: effectiveLocalId,
        );
        await _removePendingSyncIds({effectiveLocalId, cloudId});
        await _unhideTemplateId(cloudId);
        await SharedPreferencesHelper.setData(
          _prefTemplatesLastUpdatedKey,
          DateTime.now().toIso8601String(),
        );
        return (template: synced, syncedToCloud: true);
      }
    } catch (e) {
      log('⚠️ [WorkoutTemplateService] Cloud template sync error: $e');
    }

    // 3. في حال فشل الاتصال بالسحابة: تسجيله للمزامنة التلقائية لاحقاً
    await _addPendingSyncId(effectiveLocalId);
    return (template: localSaved, syncedToCloud: false);
  }

  /// حذف قالب من مكتبة المدرب وإبطال الكاش فورياً
  static Future<void> deleteCustomTemplate(String templateId) async {
    final customList = await getCustomTemplatesOnly();
    customList.removeWhere((t) => t.id == templateId);
    await _persistCustomTemplates(customList);
    await _removePendingSyncIds({templateId});
    await SharedPreferencesHelper.setData(
      _prefTemplatesLastUpdatedKey,
      DateTime.now().toIso8601String(),
    );

    await _hideTemplateId(templateId);

    if (_uuidPattern.hasMatch(templateId)) {
      try {
        final client = Supabase.instance.client;
        await client.from('exercises').delete().eq('workout_id', templateId);
        await client.from('workouts').delete().eq('id', templateId);
      } catch (e) {
        log('⚠️ [WorkoutTemplateService] Cloud delete error: $e');
      }
    }
  }

  static Future<void> _upsertLocalTemplate(
    WorkoutTemplateModel template, {
    String? replaceOldId,
  }) async {
    final customList = await getCustomTemplatesOnly();
    customList.removeWhere((t) =>
        (replaceOldId != null && t.id == replaceOldId) ||
        t.id == template.id ||
        t.title.trim().toLowerCase() == template.title.trim().toLowerCase());
    customList.insert(0, template);
    await _persistCustomTemplates(customList);
  }

  static Future<void> _persistCustomTemplates(
    List<WorkoutTemplateModel> list,
  ) async {
    final encoded = jsonEncode(list.map((t) => t.toJson()).toList());
    await SharedPreferencesHelper.setData(_prefTemplatesKey, encoded);
  }

  /// جلب القوالب الخاصة بالمدرب المخزنة محلياً
  static Future<List<WorkoutTemplateModel>> getCustomTemplatesOnly() async {
    final List<WorkoutTemplateModel> list = [];
    try {
      final jsonStr =
          await SharedPreferencesHelper.getString(_prefTemplatesKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr) as List;
        for (final item in decoded) {
          list.add(WorkoutTemplateModel.fromJson(item as Map<String, dynamic>));
        }
      }
    } catch (_) {}
    return list;
  }

  // ─── إدارة قائمة انتظار المزامنة ───

  static Future<Set<String>> _getPendingSyncIds() async {
    try {
      final raw = await SharedPreferencesHelper.getString(_prefPendingSyncKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        return decoded.map((e) => e.toString()).toSet();
      }
    } catch (_) {}
    return {};
  }

  static Future<void> _addPendingSyncId(String id) async {
    final pending = await _getPendingSyncIds();
    if (pending.add(id)) {
      await SharedPreferencesHelper.setData(
        _prefPendingSyncKey,
        jsonEncode(pending.toList()),
      );
    }
  }

  static Future<void> _removePendingSyncIds(Set<String> ids) async {
    final pending = await _getPendingSyncIds();
    final before = pending.length;
    pending.removeAll(ids);
    if (pending.length != before) {
      await SharedPreferencesHelper.setData(
        _prefPendingSyncKey,
        jsonEncode(pending.toList()),
      );
    }
  }

  // ─── إدارة القوالب المحذوفة ───

  static Future<Set<String>> _getHiddenTemplateIds() async {
    try {
      final jsonStr =
          await SharedPreferencesHelper.getString(_prefHiddenTemplatesKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = jsonDecode(jsonStr) as List;
        return decoded.map((e) => e.toString()).toSet();
      }
    } catch (_) {}
    return {};
  }

  static Future<void> _hideTemplateId(String id) async {
    final hidden = await _getHiddenTemplateIds();
    if (hidden.add(id)) {
      await SharedPreferencesHelper.setData(
        _prefHiddenTemplatesKey,
        jsonEncode(hidden.toList()),
      );
    }
  }

  static Future<void> _unhideTemplateId(String id) async {
    final hidden = await _getHiddenTemplateIds();
    if (hidden.remove(id)) {
      await SharedPreferencesHelper.setData(
        _prefHiddenTemplatesKey,
        jsonEncode(hidden.toList()),
      );
    }
  }

  // ─── المزامنة السحابية مع Supabase ───

  static Future<List<WorkoutTemplateModel>> _fetchCloudTemplates() async {
    final client = Supabase.instance.client;
    final workoutsRes = await client
        .from('workouts')
        .select('*, exercises(*)')
        .eq('trainee_id', 'coach_template')
        .order('created_at', ascending: false);

    final List<WorkoutTemplateModel> list = [];
    for (final w in (workoutsRes as List).whereType<Map>()) {
      final workoutId = w['id']?.toString() ?? '';
      if (workoutId.isEmpty) continue;

      final rawExercises = (w['exercises'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList()
        ..sort((a, b) {
          final aIdx = (a['order_index'] as num?)?.toInt() ?? 0;
          final bIdx = (b['order_index'] as num?)?.toInt() ?? 0;
          return aIdx.compareTo(bIdx);
        });

      final exercises = rawExercises
          .map((e) => ExerciseTemplateItem(
                name: e['name'] as String? ?? 'تمرين',
                technicalTip: e['technical_tip'] as String? ?? '',
                targetSets: (e['target_sets'] as num?)?.toInt() ?? 3,
                targetRepsRange: e['target_reps_range'] as String? ?? '8-10',
                restSeconds: (e['rest_seconds'] as num?)?.toInt() ?? 90,
                rir: (e['rir'] as num?)?.toInt() ?? 2,
                tempo: e['tempo'] as String? ?? '2-0-1-0',
                videoUrl: e['video_guide_url'] as String?,
              ))
          .toList();

      list.add(WorkoutTemplateModel(
        id: workoutId,
        title: w['title'] as String? ?? 'جدول تدريبي',
        targetMuscles: w['target_muscles'] != null
            ? List<String>.from(w['target_muscles'] as List)
            : const [],
        introVideoUrl:
            w['introVideoUrl'] as String? ?? w['intro_video_url'] as String?,
        pdfAttachmentUrl: w['pdfAttachmentUrl'] as String? ??
            w['pdf_attachment_url'] as String?,
        exercises: exercises,
        isCustom: true,
        isSyncedToCloud: true,
      ));
    }
    return list;
  }

  static Future<String?> _syncTemplateToCloud(WorkoutTemplateModel tmpl) async {
    final client = Supabase.instance.client;
    final workoutPayload = {
      'coach_id': 'admin_template',
      'trainee_id': 'coach_template',
      'title': tmpl.title,
      'target_muscles': tmpl.targetMuscles,
      if (tmpl.introVideoUrl != null) 'intro_video_url': tmpl.introVideoUrl,
      if (tmpl.pdfAttachmentUrl != null)
        'pdf_attachment_url': tmpl.pdfAttachmentUrl,
    };

    String workoutId = tmpl.id;
    final bool isExistingUuid = _uuidPattern.hasMatch(workoutId);
    List<Map<String, dynamic>> backupExercises = const [];

    if (isExistingUuid) {
      await client.from('workouts').upsert({
        'id': workoutId,
        ...workoutPayload,
      });
      final existingEx = await client
          .from('exercises')
          .select()
          .eq('workout_id', workoutId);
      backupExercises = (existingEx as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      await client.from('exercises').delete().eq('workout_id', workoutId);
    } else {
      final inserted = await client
          .from('workouts')
          .insert(workoutPayload)
          .select('id')
          .single();
      workoutId = inserted['id'] as String;
    }

    if (tmpl.exercises.isNotEmpty) {
      final batchPayload = tmpl.exercises.asMap().entries.map((entry) {
        final ex = entry.value;
        return {
          'workout_id': workoutId,
          'name': ex.name,
          'video_guide_url': ex.videoUrl,
          'technical_tip': ex.technicalTip,
          'target_sets': ex.targetSets,
          'target_reps_range': ex.targetRepsRange,
          'rest_seconds': ex.restSeconds,
          'rir': ex.rir,
          'tempo': ex.tempo,
          'order_index': entry.key,
        };
      }).toList();

      try {
        await client.from('exercises').insert(batchPayload);
      } catch (e) {
        // Restore previous exercises if updating, or clean orphan workout on insert.
        if (isExistingUuid && backupExercises.isNotEmpty) {
          try {
            await client.from('exercises').insert(backupExercises);
          } catch (_) {}
        } else if (!isExistingUuid) {
          try {
            await client.from('workouts').delete().eq('id', workoutId);
          } catch (_) {}
        }
        rethrow;
      }
    }

    return workoutId;
  }
}
