import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';

class AiCopilotComposer extends StatelessWidget {
  final TextEditingController controller;
  final bool isCoach;
  final bool isSending;
  final bool showFaqToggle;
  final bool faqMode;
  final ValueChanged<bool>? onToggleFaq;
  final VoidCallback onSend;
  final VoidCallback onVoiceTap;

  const AiCopilotComposer({
    super.key,
    required this.controller,
    required this.isCoach,
    required this.isSending,
    this.showFaqToggle = false,
    this.faqMode = false,
    this.onToggleFaq,
    required this.onSend,
    required this.onVoiceTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AiCopilotTokens.surface,
        border: Border(top: BorderSide(color: AiCopilotTokens.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 10.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showFaqToggle && onToggleFaq != null) ...[
                FilterChip(
                  label: Text(
                    'من إجابات الكابتن المعتمدة فقط',
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5.sp),
                  ),
                  selected: faqMode,
                  selectedColor: AiCopilotTokens.primarySoft,
                  checkmarkColor: AiCopilotTokens.primary,
                  onSelected: onToggleFaq,
                ),
                SizedBox(height: 6.h),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: AiCopilotTokens.canvas,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: AiCopilotTokens.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) {
                                if (!isSending) onSend();
                              },
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 13.sp,
                                color: AiCopilotTokens.inkPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: isCoach
                                    ? 'اسأل عن متدرب، رقم، خطة، أو تعديل...'
                                    : 'اسألني عن تمرينك أو وجباتك...',
                                hintStyle: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12.sp,
                                  color: AiCopilotTokens.inkMuted,
                                ),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 10.h,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'إدخال صوتي',
                            onPressed: isSending ? null : onVoiceTap,
                            icon: const Icon(
                              Icons.mic_none_rounded,
                              color: AiCopilotTokens.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  SizedBox(
                    width: 44.r,
                    height: 44.r,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: AiCopilotTokens.primary,
                      ),
                      onPressed: isSending ? null : onSend,
                      icon: isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.arrow_upward_rounded,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
