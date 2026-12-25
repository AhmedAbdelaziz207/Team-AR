import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/services/ai_voice_service.dart';

/// Feature 17: Voice command modal sheet with graceful permission handling,
/// live Egyptian-Arabic STT (`speech_to_text`), fallback recording (`record`),
/// and text editing before preview -> confirm -> apply -> undo.
Future<String?> showAiVoiceCommandSheet(
  BuildContext context, {
  required AiVoiceService voiceService,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AiVoiceCommandSheet(voiceService: voiceService),
  );
}

class _AiVoiceCommandSheet extends StatefulWidget {
  final AiVoiceService voiceService;
  const _AiVoiceCommandSheet({required this.voiceService});

  @override
  State<_AiVoiceCommandSheet> createState() => _AiVoiceCommandSheetState();
}

class _AiVoiceCommandSheetState extends State<_AiVoiceCommandSheet> {
  final TextEditingController _transcriptCtrl = TextEditingController();
  bool _isListening = false;
  bool _usingFallbackRecord = false;
  String? _permissionNote;

  @override
  void dispose() {
    widget.voiceService.stopListening();
    _transcriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await widget.voiceService.stopListening();
      if (_usingFallbackRecord) {
        await widget.voiceService.stopFallbackRecording();
      }
      if (!mounted) return;
      setState(() {
        _isListening = false;
        _usingFallbackRecord = false;
      });
      return;
    }

    final status = await widget.voiceService.ensureMicPermission();
    if (!mounted) return;
    if (status != AiMicPermissionStatus.granted) {
      setState(() {
        _permissionNote = status == AiMicPermissionStatus.permanentlyDenied
            ? 'تم رفض إذن المايكروفون نهائياً. افتح الإعدادات أو اكتب الأمر بالأسفل.'
            : 'تحتاج لمنح إذن المايكروفون لاستخدام الصوت، أو يمكنك كتابة الأمر بالأسفل.';
      });
      return;
    }

    setState(() {
      _permissionNote = null;
      _isListening = true;
    });

    final started = await widget.voiceService.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        setState(() {
          _transcriptCtrl.text = words;
          if (isFinal) _isListening = false;
        });
      },
    );

    if (!started && mounted) {
      final fallbackOk = await widget.voiceService.startFallbackRecording();
      if (!mounted) return;
      setState(() {
        _usingFallbackRecord = fallbackOk;
        _isListening = fallbackOk;
        if (!fallbackOk) {
          _permissionNote = 'التعرّف الصوتي غير متاح الآن، اكتب الأمر بالأسفل.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 16.h + bottomInset),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'أمر صوتي أو نصي لتعديل الخطة',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'لن يتم تطبيق أي تعديل قبل عرض المعاينة وتأكيدك.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.sp,
              color: const Color(0xFF64748B),
            ),
          ),
          SizedBox(height: 12.h),
          Center(
            child: InkWell(
              onTap: _toggleMic,
              customBorder: const CircleBorder(),
              child: Container(
                width: 68.r,
                height: 68.r,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isListening
                      ? Colors.red[600]
                      : AppColors.newPrimaryColor,
                ),
                child: Icon(
                  _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: Colors.white,
                  size: 32.sp,
                ),
              ),
            ),
          ),
          if (_permissionNote != null) ...[
            SizedBox(height: 8.h),
            Text(
              _permissionNote!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.sp,
                color: Colors.red[700],
              ),
            ),
            TextButton(
              onPressed: () => widget.voiceService.openSettings(),
              child: const Text(
                'فتح إعدادات التطبيق',
                style: TextStyle(fontFamily: 'Cairo'),
              ),
            ),
          ],
          SizedBox(height: 12.h),
          TextField(
            controller: _transcriptCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'مثال: قلّل السعرات 200 أو شيل تمرين البنش...',
              hintStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.newPrimaryColor,
              minimumSize: Size.fromHeight(46.h),
            ),
            onPressed: () {
              final text = _transcriptCtrl.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(context, text);
            },
            child: const Text(
              'عرض المعاينة قبل التطبيق',
              style: TextStyle(
                fontFamily: 'Cairo',
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
