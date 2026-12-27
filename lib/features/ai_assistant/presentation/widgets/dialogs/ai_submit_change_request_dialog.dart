import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_fusion_service.dart';

/// Coach-First Guardrail: Trainee submits a structured plan/meal/pain request
/// straight to the Coach's triage inbox (never modifies the plan autonomously).
Future<bool?> showAiSubmitChangeRequestDialog(
  BuildContext context, {
  String initialType = 'plan_adjustment',
  String initialTitle = '',
  String coachId = 'admin',
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _AiSubmitChangeRequestDialog(
      initialType: initialType,
      initialTitle: initialTitle,
      coachId: coachId,
    ),
  );
}

class _AiSubmitChangeRequestDialog extends StatefulWidget {
  final String initialType;
  final String initialTitle;
  final String coachId;

  const _AiSubmitChangeRequestDialog({
    required this.initialType,
    required this.initialTitle,
    required this.coachId,
  });

  @override
  State<_AiSubmitChangeRequestDialog> createState() =>
      _AiSubmitChangeRequestDialogState();
}

class _AiSubmitChangeRequestDialogState
    extends State<_AiSubmitChangeRequestDialog> {
  late String _type = widget.initialType;
  late final TextEditingController _titleCtrl =
      TextEditingController(text: widget.initialTitle);
  final TextEditingController _detailsCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _error;

  static const Map<String, String> _types = {
    'workout_swap': 'بديل تمرين',
    'nutrition_swap': 'بديل وجبة',
    'plan_adjustment': 'تعديل جدول',
    'pain_alert': 'ألم / إجهاد للمراجعة',
  };

  @override
  void dispose() {
    _titleCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty || _isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    final userId = AiFeatureFlagsService.instance.currentUserId ?? '';
    final res = await getIt<AiFusionService>().submitChangeRequest(
      traineeId: userId,
      traineeName: 'متدرب',
      coachId: widget.coachId,
      requestType: _type,
      title: title,
      details: _detailsCtrl.text.trim(),
    );
    if (!mounted) return;
    switch (res) {
      case AiSuccess():
        Navigator.pop(context, true);
      case AiFailure(:final message):
        setState(() {
          _isSubmitting = false;
          _error = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      title: Text(
        'إرسال طلب منظم للكابتن',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 6.w,
              runSpacing: 4.h,
              children: _types.entries
                  .map(
                    (e) => ChoiceChip(
                      label: Text(
                        e.value,
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5.sp),
                      ),
                      selected: _type == e.key,
                      onSelected: (_) => setState(() => _type = e.key),
                    ),
                  )
                  .toList(),
            ),
            SizedBox(height: 10.h),
            TextField(
              controller: _titleCtrl,
              decoration: InputDecoration(
                labelText: 'عنوان الطلب',
                labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
            SizedBox(height: 8.h),
            TextField(
              controller: _detailsCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'التفاصيل للكابتن (اختياري)',
                labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
            if (_error != null) ...[
              SizedBox(height: 6.h),
              Text(
                _error!,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.sp,
                  color: Colors.red[700],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.newPrimaryColor,
          ),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'إرسال للكابتن',
                  style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
                ),
        ),
      ],
    );
  }
}
