import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';

/// Features 3, 4 & 6: Modal dialog to schedule a server-pushed digest reminder.
Future<({AiReminderType type, String title, String body, DateTime when})?>
    showAiReminderScheduleDialog(BuildContext context) {
  return showDialog(
    context: context,
    builder: (_) => const _AiReminderScheduleDialog(),
  );
}

class _AiReminderScheduleDialog extends StatefulWidget {
  const _AiReminderScheduleDialog();

  @override
  State<_AiReminderScheduleDialog> createState() =>
      _AiReminderScheduleDialogState();
}

class _AiReminderScheduleDialogState extends State<_AiReminderScheduleDialog> {
  AiReminderType _type = AiReminderType.workout;
  final TextEditingController _titleCtrl =
      TextEditingController(text: 'تذكير تمرين النهاردة');
  final TextEditingController _bodyCtrl =
      TextEditingController(text: 'جاهز نكمل خطتنا النهاردة؟');
  int _hoursAhead = 2;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      title: Text(
        'جدولة تذكير للمتدرب',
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
            children: AiReminderType.values
                .map(
                  (t) => ChoiceChip(
                    label: Text(
                      t.labelAr,
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5.sp),
                    ),
                    selected: _type == t,
                    onSelected: (_) => setState(() {
                      _type = t;
                      _titleCtrl.text = t.labelAr;
                    }),
                  ),
                )
                .toList(),
          ),
          SizedBox(height: 10.h),
          TextField(
            controller: _titleCtrl,
            decoration: InputDecoration(
              labelText: 'عنوان الإشعار',
              labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
          SizedBox(height: 8.h),
          TextField(
            controller: _bodyCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'نص التذكير',
              labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
          SizedBox(height: 8.h),
          DropdownButtonFormField<int>(
            initialValue: _hoursAhead,
            decoration: InputDecoration(
              labelText: 'موعد الإرسال',
              labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
            items: const [
              DropdownMenuItem(value: 1, child: Text('بعد ساعة')),
              DropdownMenuItem(value: 2, child: Text('بعد ساعتين')),
              DropdownMenuItem(value: 12, child: Text('بعد 12 ساعة')),
              DropdownMenuItem(value: 24, child: Text('غداً في نفس الوقت')),
            ],
            onChanged: (v) => setState(() => _hoursAhead = v ?? 2),
          ),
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
            final title = _titleCtrl.text.trim();
            final body = _bodyCtrl.text.trim();
            if (title.isEmpty) return;
            Navigator.pop(
              context,
              (
                type: _type,
                title: title,
                body: body,
                when: DateTime.now().add(Duration(hours: _hoursAhead)),
              ),
            );
          },
          child: const Text(
            'جدولة',
            style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
          ),
        ),
      ],
    );
  }
}
