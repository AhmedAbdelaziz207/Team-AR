import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';

/// Feature 14: "مفيش أدوات؟" exercise alternative picker strictly from DB catalog.
Future<void> showAiExerciseAlternativesSheet(
  BuildContext context, {
  required String exerciseName,
  String primaryMuscle = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AiExerciseAlternativesSheet(
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
    ),
  );
}

class _AiExerciseAlternativesSheet extends StatefulWidget {
  final String exerciseName;
  final String primaryMuscle;

  const _AiExerciseAlternativesSheet({
    required this.exerciseName,
    required this.primaryMuscle,
  });

  @override
  State<_AiExerciseAlternativesSheet> createState() =>
      _AiExerciseAlternativesSheetState();
}

class _AiExerciseAlternativesSheetState
    extends State<_AiExerciseAlternativesSheet> {
  final Set<String> _equipment = {'bodyweight', 'dumbbell', 'band'};
  bool _isLoading = false;
  List<AiCatalogExercise> _items = const [];
  String? _error;

  static const Map<String, String> _labels = {
    'bodyweight': 'وزن الجسم',
    'dumbbell': 'دمبل',
    'band': 'حبل مقاومة',
    'barbell': 'بار',
    'machine': 'جهاز',
  };

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final repo = getIt<AiAssistantRepository>();
    final userId = AiFeatureFlagsService.instance.currentUserId ?? '';
    final res = await repo.getExerciseAlternatives(
      userId: userId,
      exerciseName: widget.exerciseName,
      primaryMuscle: widget.primaryMuscle,
      availableEquipment: _equipment.toList(),
    );
    if (!mounted) return;
    switch (res) {
      case AiSuccess(:final data):
        setState(() {
          _isLoading = false;
          _items = data;
        });
      case AiFailure(:final message):
        setState(() {
          _isLoading = false;
          _error = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxHeight: 0.72.sh),
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(10.r),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'بدائل لـ "${widget.exerciseName}"',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 6.w,
            children: _labels.entries.map((entry) {
              final selected = _equipment.contains(entry.key);
              return FilterChip(
                label: Text(
                  entry.value,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 11.sp),
                ),
                selected: selected,
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _equipment.add(entry.key);
                    } else if (_equipment.length > 1) {
                      _equipment.remove(entry.key);
                    }
                  });
                  _fetch();
                },
              );
            }).toList(),
          ),
          SizedBox(height: 12.h),
          Flexible(
            child: _isLoading
                ? const AiLoadingSkeleton(rows: 3)
                : _error != null
                    ? AiErrorRetryCard(message: _error!, onRetry: _fetch)
                    : _items.isEmpty
                        ? const AiEmptyCard(
                            icon: Icons.fitness_center_outlined,
                            title: 'مفيش بديل مناسب متاح',
                            subtitle: 'جرّب إضافة أداة أخرى بالأعلى.',
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: _items.length,
                            separatorBuilder: (_, __) => SizedBox(height: 8.h),
                            itemBuilder: (_, i) {
                              final ex = _items[i];
                              return ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                  side: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                  ),
                                ),
                                leading: const Icon(
                                  Icons.swap_horiz_rounded,
                                  color: AppColors.newPrimaryColor,
                                ),
                                title: Text(
                                  ex.nameAr,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  ex.reasonAr ??
                                      '${ex.defaultSets} × ${ex.defaultReps}',
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 11.sp,
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
