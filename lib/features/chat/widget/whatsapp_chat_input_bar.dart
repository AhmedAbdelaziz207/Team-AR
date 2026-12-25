import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';

/// Text-only WhatsApp-style input bar (no voice/mic controls).
class WhatsAppChatInputBar extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onSend;

  const WhatsAppChatInputBar({
    super.key,
    required this.controller,
    required this.onSend,
  });

  @override
  State<WhatsAppChatInputBar> createState() => _WhatsAppChatInputBarState();
}

class _WhatsAppChatInputBarState extends State<WhatsAppChatInputBar> {
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = widget.controller.text.trim().isNotEmpty;
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final nextHasText = widget.controller.text.trim().isNotEmpty;
    if (nextHasText != _hasText && mounted) {
      setState(() => _hasText = nextHasText);
    }
  }

  void _handleSend() {
    final text = widget.controller.text.trim();
    if (text.isEmpty) return;
    HapticFeedback.lightImpact();
    widget.controller.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2F5),
        border: Border(
          top: BorderSide(color: Colors.grey.withValues(alpha: 0.18)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: TextField(
                controller: widget.controller,
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14.5.sp,
                  color: const Color(0xFF111B21),
                ),
                decoration: InputDecoration(
                  hintText: safeTr('chat.inputHint',
                      fallback: 'اكتب رسالتك...', context: context),
                  hintStyle: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    color: const Color(0xFF667781),
                  ),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 10.h,
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          SizedBox(width: 8.w),
          Material(
            color: _hasText ? const Color(0xFF00A884) : AppColors.grey.withValues(alpha: 0.45),
            shape: const CircleBorder(),
            elevation: _hasText ? 2 : 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _hasText ? _handleSend : null,
              child: Padding(
                padding: EdgeInsets.all(11.r),
                child: Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 20.sp,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
