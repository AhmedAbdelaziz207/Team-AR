import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/chat/model/chat_model.dart';

/// WhatsApp-style text message bubble with delivery/read ticks and long-press menu.
class WhatsAppMessageBubble extends StatelessWidget {
  final ChatMessageModel message;
  final bool isMe;
  final bool isDelivered;
  final String formattedTime;
  final VoidCallback onLongPress;
  final VoidCallback? onRetry;

  const WhatsAppMessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    this.isDelivered = false,
    required this.formattedTime,
    required this.onLongPress,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final bool isFailed = message.status == 'failed';
    final bool isSending = message.status == 'sending';
    final bool isRead = message.isRead == true || message.status == 'read';
    final bool effectiveDelivered = isDelivered ||
        message.isDelivered == true ||
        message.status == 'delivered';

    final bubbleColor = isMe
        ? (isFailed ? const Color(0xFFFEE2E2) : const Color(0xFFD9FDD3))
        : Colors.white;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        onTap: isFailed ? onRetry : null,
        child: Container(
          constraints: BoxConstraints(maxWidth: 0.78.sw),
          margin: EdgeInsets.symmetric(vertical: 3.h, horizontal: 2.w),
          padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 6.h),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(14.r),
              topRight: Radius.circular(14.r),
              bottomLeft: Radius.circular(isMe ? 14.r : 3.r),
              bottomRight: Radius.circular(isMe ? 3.r : 14.r),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
            border: isFailed
                ? Border.all(color: Colors.red.withValues(alpha: 0.45))
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message.message ?? '',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.5.sp,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF111B21),
                ),
              ),
              SizedBox(height: 3.h),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    isFailed
                        ? safeTr(
                            'chat.statusFailed',
                            fallback: 'فشل الإرسال — اضغط لإعادة المحاولة',
                            context: context,
                          )
                        : formattedTime,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: isFailed
                          ? Colors.red[700]
                          : const Color(0xFF667781),
                      fontWeight: isFailed ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  if (isMe) ...[
                    SizedBox(width: 4.w),
                    _StatusTick(
                      isSending: isSending,
                      isFailed: isFailed,
                      isDelivered: effectiveDelivered,
                      isRead: isRead,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusTick extends StatelessWidget {
  final bool isSending;
  final bool isFailed;
  final bool isDelivered;
  final bool isRead;

  const _StatusTick({
    required this.isSending,
    required this.isFailed,
    required this.isDelivered,
    required this.isRead,
  });

  @override
  Widget build(BuildContext context) {
    if (isSending) {
      return Icon(
        Icons.access_time_rounded,
        size: 13.sp,
        color: const Color(0xFF667781),
      );
    }
    if (isFailed) {
      return Icon(
        Icons.error_outline_rounded,
        size: 14.sp,
        color: Colors.red[700],
      );
    }
    if (isRead) {
      return Icon(
        Icons.done_all_rounded,
        size: 15.sp,
        color: const Color(0xFF53BDEB),
      );
    }
    if (isDelivered) {
      return Icon(
        Icons.done_all_rounded,
        size: 15.sp,
        color: const Color(0xFF667781),
      );
    }
    return Icon(
      Icons.done_rounded,
      size: 15.sp,
      color: const Color(0xFF667781),
    );
  }
}
