import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

/// Shows a modal bottom sheet allowing the coach to add categorized guidance notes
/// directly onto a trainee's Smart Athletic Record.
Future<void> showAddCoachNoteSheet({
  required BuildContext context,
  required Future<bool> Function(String note, String category) onSubmit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
    ),
    builder: (_) => _AddCoachNoteSheetContent(onSubmit: onSubmit),
  );
}

class _AddCoachNoteSheetContent extends StatefulWidget {
  final Future<bool> Function(String note, String category) onSubmit;

  const _AddCoachNoteSheetContent({required this.onSubmit});

  @override
  State<_AddCoachNoteSheetContent> createState() =>
      _AddCoachNoteSheetContentState();
}

class _AddCoachNoteSheetContentState extends State<_AddCoachNoteSheetContent> {
  final TextEditingController _noteCtrl = TextEditingController();
  String _category = 'workout';
  bool _isSubmitting = false;

  List<(String, String)> _categories(BuildContext context) => [
        (
          'workout',
          safeTr('record.chipWorkout', fallback: '🏋️ تمرين', context: context)
        ),
        (
          'diet',
          safeTr('record.chipDiet', fallback: '🥗 تغذية', context: context)
        ),
        (
          'recovery',
          safeTr('record.chipRecovery',
              fallback: '😴 استشفاء', context: context)
        ),
        (
          'praise',
          safeTr('record.chipPraise', fallback: '🏆 تشجيع', context: context)
        ),
        (
          'general',
          safeTr('record.chipGeneral', fallback: '💬 عام', context: context)
        ),
      ];

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty || _isSubmitting) return;
    setState(() => _isSubmitting = true);

    final ok = await widget.onSubmit(text, _category);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10.r),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            safeTr(
              'record.addCoachNoteTitle',
              fallback: 'إضافة توجيه في سجل المتدرب',
              context: context,
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.5.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: _categories(context).map((cat) {
              final selected = _category == cat.$1;
              return ChoiceChip(
                label: Text(
                  cat.$2,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : const Color(0xFF334155),
                  ),
                ),
                selected: selected,
                selectedColor: const Color(0xFF102E50),
                onSelected: (_) => setState(() => _category = cat.$1),
              );
            }).toList(),
          ),
          SizedBox(height: 12.h),
          TextField(
            controller: _noteCtrl,
            minLines: 3,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: safeTr(
                'record.addCoachNoteHint',
                fallback: 'اكتب توجيهك الفني أو ملاحظتك الغذائية للمتدرب...',
                context: context,
              ),
              floatingLabelBehavior: FloatingLabelBehavior.auto,
              alignLabelWithHint: true,
              labelStyle: const TextStyle(fontFamily: 'Cairo'),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
          ),
          SizedBox(height: 14.h),
          SizedBox(
            height: 48.h,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _isSubmitting
                    ? safeTr('common.sending',
                        fallback: 'جاري الإرسال...', context: context)
                    : safeTr('record.pinNoteBtn',
                        fallback: 'تثبيت التوجيه بالسجل', context: context),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF102E50),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
