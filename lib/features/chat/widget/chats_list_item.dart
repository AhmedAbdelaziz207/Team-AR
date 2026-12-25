import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import '../logic/chat_cubit.dart';

class ChatsListItem extends StatelessWidget {
  const ChatsListItem({
    super.key,
    required this.user,
    this.isOnline = false,
    this.onTap,
  });

  final ChatUserModel user;
  final bool isOnline;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasUnread = (user.numOfUnReadMessages ?? 0) > 0;
    final String displayName =
        (user.userName != null && user.userName!.trim().isNotEmpty)
            ? user.userName!.trim()
            : safeTr('common.member', fallback: 'مستخدم', context: context);
    final String initialChar = displayName.substring(0, 1).toUpperCase();

    final String subtitleText =
        (user.lastMessage != null && user.lastMessage!.trim().isNotEmpty)
            ? user.lastMessage!.trim()
            : (user.email != null && user.email!.trim().isNotEmpty)
                ? user.email!.trim()
                : (user.phoneNumber ??
                    safeTr('chat.tapToStartChat',
                        fallback: 'اضغط لبدء المحادثة', context: context));

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: hasUnread
              ? const Color(0xFF00A884).withValues(alpha: 0.4)
              : Colors.grey.withValues(alpha: 0.14),
          width: hasUnread ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(16.r),
          onTap: onTap ??
              () async {
                final chatCubit = context.read<ChatCubit>();
                final id = user.id ?? '';
                if (id.isNotEmpty) {
                  await chatCubit.markChatReadImmediately(id);
                }
                if (!context.mounted) return;
                await Navigator.pushNamed(context, Routes.chat, arguments: user);
                if (context.mounted) {
                  if (id.isNotEmpty) {
                    await chatCubit.markChatReadImmediately(id);
                  }
                  await chatCubit.refreshChatsSilently();
                }
              },
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            child: Row(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 50.r,
                      height: 50.r,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            AppColors.newSecondaryColor.withValues(alpha: 0.85),
                            AppColors.newPrimaryColor.withValues(alpha: 0.85),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          initialChar,
                          style: TextStyle(
                            fontSize: 20.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    if (isOnline)
                      Positioned(
                        bottom: 1,
                        right: 1,
                        child: Container(
                          width: 13.r,
                          height: 13.r,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        subtitleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.sp,
                          color: hasUnread
                              ? const Color(0xFF111B21)
                              : AppColors.grey,
                          fontWeight:
                              hasUnread ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 10.w),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (user.lastMessageDateTime != null &&
                        user.lastMessageDateTime!.isNotEmpty)
                      Text(
                        _formatDate(user.lastMessageDateTime),
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: hasUnread
                              ? const Color(0xFF00A884)
                              : AppColors.grey,
                          fontWeight:
                              hasUnread ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    if (hasUnread) ...[
                      SizedBox(height: 6.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 3.h,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00A884),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Text(
                          '${user.numOfUnReadMessages}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(String? dateTimeStr) {
    if (dateTimeStr == null || dateTimeStr.isEmpty) return '';
    try {
      final dt = DateTime.parse(dateTimeStr).toLocal();
      final now = DateTime.now();
      if (dt.day == now.day && dt.month == now.month && dt.year == now.year) {
        final hour =
            dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
        final period = dt.hour >= 12
            ? safeTr('common.pm', fallback: 'م')
            : safeTr('common.am', fallback: 'ص');
        final minute = dt.minute.toString().padLeft(2, '0');
        return '$hour:$minute $period';
      }
      return '${dt.day}/${dt.month}';
    } catch (_) {
      return '';
    }
  }
}
