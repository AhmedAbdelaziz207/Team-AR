import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';

class AiCopilotMessageBubble extends StatelessWidget {
  final AiCopilotMessage message;
  final Widget? inlineCard;
  final VoidCallback onHelpful;
  final VoidCallback onNotHelpful;
  final VoidCallback onReport;
  final VoidCallback onSpeak;

  const AiCopilotMessageBubble({
    super.key,
    required this.message,
    this.inlineCard,
    required this.onHelpful,
    required this.onNotHelpful,
    required this.onReport,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          margin: EdgeInsets.only(bottom: 10.h),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          constraints: BoxConstraints(maxWidth: 0.82.sw),
          decoration: BoxDecoration(
            color: AiCopilotTokens.primary,
            borderRadius: BorderRadiusDirectional.only(
              topStart: Radius.circular(16.r),
              topEnd: Radius.circular(16.r),
              bottomStart: Radius.circular(16.r),
              bottomEnd: Radius.circular(4.r),
            ),
          ),
          child: Text(
            message.text,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.sp,
              height: 1.45,
              color: Colors.white,
            ),
          ),
        ),
      );
    }

    final isSafety = message.blockedSafety;
    return Padding(
      padding: EdgeInsets.only(bottom: 14.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: isSafety
                  ? AiCopilotTokens.dangerSoft
                  : AiCopilotTokens.surface,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: isSafety
                    ? AiCopilotTokens.dangerBorder
                    : AiCopilotTokens.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isSafety) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.health_and_safety_outlined,
                        color: AiCopilotTokens.danger,
                        size: 17,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        'تنبيه سلامة طبي فوري',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w800,
                          color: AiCopilotTokens.danger,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                ],
                Text(
                  message.text,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.sp,
                    height: 1.5,
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
                if (!isSafety) ...[
                  SizedBox(height: 4.h),
                  AiResponseFeedbackBar(
                    onHelpful: onHelpful,
                    onNotHelpful: onNotHelpful,
                    onReport: onReport,
                    onSpeak: onSpeak,
                  ),
                ],
              ],
            ),
          ),
          if (inlineCard != null) ...[
            SizedBox(height: 8.h),
            inlineCard!,
          ],
        ],
      ),
    );
  }
}
