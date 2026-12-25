import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';

/// Feature 5: Modal editor to add or edit a coach-approved FAQ entry.
Future<({String question, String answer})?> showAiFaqEditorDialog(
  BuildContext context, {
  AiFaqItem? existing,
}) {
  return showDialog<({String question, String answer})>(
    context: context,
    builder: (_) => _AiFaqEditorDialog(existing: existing),
  );
}

class _AiFaqEditorDialog extends StatefulWidget {
  final AiFaqItem? existing;
  const _AiFaqEditorDialog({this.existing});

  @override
  State<_AiFaqEditorDialog> createState() => _AiFaqEditorDialogState();
}

class _AiFaqEditorDialogState extends State<_AiFaqEditorDialog> {
  late final TextEditingController _questionCtrl =
      TextEditingController(text: widget.existing?.question ?? '');
  late final TextEditingController _answerCtrl =
      TextEditingController(text: widget.existing?.answer ?? '');
  String? _validationError;

  @override
  void dispose() {
    _questionCtrl.dispose();
    _answerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      title: Text(
        widget.existing == null ? 'إضافة سؤال معتمد' : 'تعديل السؤال المعتمد',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _questionCtrl,
            decoration: InputDecoration(
              labelText: 'السؤال المتكرر',
              labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
          SizedBox(height: 10.h),
          TextField(
            controller: _answerCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'الإجابة المعتمدة من الكابتن',
              labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
          if (_validationError != null) ...[
            SizedBox(height: 6.h),
            Text(
              _validationError!,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                color: Colors.red[700],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.newPrimaryColor,
          ),
          onPressed: () {
            final q = _questionCtrl.text.trim();
            final a = _answerCtrl.text.trim();
            if (q.length < 3 || a.length < 3) {
              setState(
                () => _validationError = 'يرجى كتابة سؤال وإجابة واضحين.',
              );
              return;
            }
            Navigator.pop(context, (question: q, answer: a));
          },
          child: const Text(
            'حفظ',
            style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
          ),
        ),
      ],
    );
  }
}
