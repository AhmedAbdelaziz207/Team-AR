import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/chat/model/chat_model.dart';

/// Displays WhatsApp-style message receipt status (sent / delivered / read)
/// alongside Copy & Delete actions on long-press.
Future<void> showMessageActionsSheet({
  required BuildContext context,
  required ChatMessageModel message,
  required bool isMe,
  required bool isDelivered,
  required String Function(String?) formatTime,
  required Future<void> Function(String cloudId) onDeleteCloudMessage,
}) {
  final text = message.message ?? '';
  final bool isFailed = message.status == 'failed';
  final bool isSending = message.status == 'sending';
  final bool isRead = message.isRead == true || message.status == 'read';

  return showModalBottomSheet<void>(
    context: context,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18.r)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMe)
              _ReceiptStatusHeader(
                isSending: isSending,
                isFailed: isFailed,
                isRead: isRead,
                isDelivered: isDelivered,
                readAt: formatTime(message.readAt),
                deliveredAt: formatTime(message.deliveredAt),
                sentAt: formatTime(message.timestamp),
              ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(
                safeTr('chat.copyText',
                    fallback: 'نسخ النص', context: sheetCtx),
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
              onTap: () {
                Clipboard.setData(ClipboardData(text: text));
                Navigator.pop(sheetCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      safeTr('chat.messageCopied',
                          fallback: 'تم نسخ الرسالة', context: context),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            if (isMe && message.cloudId != null && message.cloudId!.isNotEmpty)
              ListTile(
                leading:
                    const Icon(Icons.delete_outline_rounded, color: Colors.red),
                title: Text(
                  safeTr('chat.deleteMessage',
                      fallback: 'حذف الرسالة', context: sheetCtx),
                  style: const TextStyle(
                      fontFamily: 'Cairo', color: Colors.red),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await onDeleteCloudMessage(message.cloudId!);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class _ReceiptStatusHeader extends StatelessWidget {
  final bool isSending;
  final bool isFailed;
  final bool isRead;
  final bool isDelivered;
  final String readAt;
  final String deliveredAt;
  final String sentAt;

  const _ReceiptStatusHeader({
    required this.isSending,
    required this.isFailed,
    required this.isRead,
    required this.isDelivered,
    required this.readAt,
    required this.deliveredAt,
    required this.sentAt,
  });

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color iconColor;
    final String title;
    final String timeHint;

    if (isSending) {
      icon = Icons.access_time_rounded;
      iconColor = const Color(0xFF667781);
      title = safeTr('chat.statusSending',
          fallback: 'جاري الإرسال...', context: context);
      timeHint = '';
    } else if (isFailed) {
      icon = Icons.error_outline_rounded;
      iconColor = Colors.red[700]!;
      title = safeTr('chat.statusFailed',
          fallback: 'فشل الإرسال — اضغط لإعادة المحاولة', context: context);
      timeHint = '';
    } else if (isRead) {
      icon = Icons.done_all_rounded;
      iconColor = const Color(0xFF53BDEB);
      title = safeTr('chat.statusRead',
          fallback: 'تمت القراءة', context: context);
      timeHint = readAt;
    } else if (isDelivered) {
      icon = Icons.done_all_rounded;
      iconColor = const Color(0xFF667781);
      title = safeTr('chat.statusDelivered',
          fallback: 'تم الاستلام', context: context);
      timeHint = deliveredAt.isNotEmpty ? deliveredAt : sentAt;
    } else {
      icon = Icons.done_rounded;
      iconColor = const Color(0xFF667781);
      title = safeTr(
        'chat.statusSent',
        fallback: 'تم الإرسال للسيرفر (في انتظار الاستلام)',
        context: context,
      );
      timeHint = sentAt;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: Icon(icon, color: iconColor),
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w700,
            ),
          ),
          trailing: timeHint.isNotEmpty
              ? Text(
                  timeHint,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
        const Divider(height: 1),
      ],
    );
  }
}
