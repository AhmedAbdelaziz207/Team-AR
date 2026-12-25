import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';

/// Store-compliance dialog allowing users to report an inaccurate AI answer.
Future<String?> showAiReportResponseDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => const _AiReportResponseDialog(),
  );
}

class _AiReportResponseDialog extends StatefulWidget {
  const _AiReportResponseDialog();

  @override
  State<_AiReportResponseDialog> createState() =>
      _AiReportResponseDialogState();
}

class _AiReportResponseDialogState extends State<_AiReportResponseDialog> {
  final TextEditingController _reasonCtrl = TextEditingController();
  String _selectedReason = 'معلومة غير دقيقة';

  static const List<String> _presets = [
    'معلومة غير دقيقة',
    'رد غير مناسب',
    'محتوى طبي غير مرغوب',
    'سبب آخر',
  ];

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      title: Text(
        'الإبلاغ عن رد غير دقيق',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6.w,
            runSpacing: 6.h,
            children: _presets
                .map(
                  (preset) => ChoiceChip(
                    label: Text(
                      preset,
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.sp),
                    ),
                    selected: _selectedReason == preset,
                    onSelected: (_) => setState(() => _selectedReason = preset),
                  ),
                )
                .toList(),
          ),
          SizedBox(height: 10.h),
          TextField(
            controller: _reasonCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'تفاصيل إضافية (اختياري)...',
              hintStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctxOr(context)),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.newPrimaryColor,
          ),
          onPressed: () {
            final extra = _reasonCtrl.text.trim();
            final combined =
                extra.isEmpty ? _selectedReason : '$_selectedReason: $extra';
            Navigator.pop(context, combined);
          },
          child: const Text(
            'إرسال البلاغ',
            style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
          ),
        ),
      ],
    );
  }

  BuildContext ctxOr(BuildContext c) => c;
}
