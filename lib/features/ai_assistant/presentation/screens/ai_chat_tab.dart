import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_hub_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_report_response_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_trainee_disambiguation_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_voice_service.dart';

/// Tab covering general AI chat, approved FAQ mode (Feature 5),
/// trainee lookup by name with disambiguation (Feature 16), TTS, and feedback.
class AiChatTab extends StatefulWidget {
  final String userId;
  final String coachId;
  final bool isCoach;
  final AiVoiceService voiceService;
  final List<Map<String, String>> trainees;
  final ValueChanged<({String id, String name})>? onSelectTrainee;

  const AiChatTab({
    super.key,
    required this.userId,
    required this.coachId,
    required this.isCoach,
    required this.voiceService,
    this.trainees = const [],
    this.onSelectTrainee,
  });

  @override
  State<AiChatTab> createState() => _AiChatTabState();
}

class _AiChatTabState extends State<AiChatTab> {
  final TextEditingController _inputCtrl = TextEditingController();
  final TextEditingController _lookupCtrl = TextEditingController();

  @override
  void dispose() {
    _inputCtrl.dispose();
    _lookupCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(BuildContext context) async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    await context.read<AiHubCubit>().sendMessage(
          userId: widget.userId,
          coachId: widget.coachId,
          text: text,
        );
  }

  Future<void> _searchTrainee(BuildContext context) async {
    final q = _lookupCtrl.text.trim();
    if (q.isEmpty) return;
    final cubit = context.read<AiHubCubit>();
    await cubit.lookupTrainee(
      userId: widget.userId,
      query: q,
      trainees: widget.trainees,
    );
    if (!context.mounted) return;
    final matches = cubit.state.lookupMatches;
    if (matches.length == 1) {
      widget.onSelectTrainee?.call(
        (id: matches.first.id, name: matches.first.name),
      );
      cubit.clearLookupMatches();
    } else if (matches.length > 1) {
      final picked = await showAiTraineeDisambiguationDialog(
        context,
        matches: matches,
      );
      if (!context.mounted || picked == null) return;
      widget.onSelectTrainee?.call((id: picked.id, name: picked.name));
      cubit.clearLookupMatches();
    }
  }

  @override
  Widget build(BuildContext context) {
    final flags = AiFeatureFlagsService.instance;
    final canLookup = widget.isCoach &&
        flags.isEnabled(AiFeatureFlag.traineeLookupByName);
    final canFaq = flags.isEnabled(AiFeatureFlag.faqAutoReply);

    return BlocBuilder<AiHubCubit, AiHubDataState>(
      builder: (context, state) {
        return Column(
          children: [
            if (canLookup)
              Padding(
                padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 4.h),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _lookupCtrl,
                        decoration: InputDecoration(
                          hintText: 'اسأل عن متدرب بالاسم (مثال: أحمد)...',
                          hintStyle: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5.sp,
                          ),
                          isDense: true,
                          prefixIcon: const Icon(Icons.person_search_rounded),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF102E50),
                      ),
                      onPressed: state.isSearching
                          ? null
                          : () => _searchTrainee(context),
                      child: const Text(
                        'بحث',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (canFaq)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                child: Row(
                  children: [
                    FilterChip(
                      label: Text(
                        'أسئلة متكررة معتمدة (FAQ)',
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11.sp),
                      ),
                      selected: state.faqMode,
                      onSelected: (v) =>
                          context.read<AiHubCubit>().toggleFaqMode(v),
                    ),
                  ],
                ),
              ),
            if (state.errorMessage != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                child: AiErrorRetryCard(message: state.errorMessage!),
              ),
            Expanded(
              child: state.messages.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: AiEmptyCard(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'ابدأ سؤالك للمساعد',
                          subtitle:
                              'الأسئلة المتكررة تُجاب من مكتبة الكابتن المعتمدة فقط.',
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.all(12.r),
                      itemCount: state.messages.length,
                      itemBuilder: (ctx, i) {
                        final msg = state.messages[i];
                        return Align(
                          alignment: msg.isUser
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          child: Container(
                            margin: EdgeInsets.only(bottom: 8.h),
                            padding: EdgeInsets.all(11.r),
                            constraints: BoxConstraints(maxWidth: 0.8.sw),
                            decoration: BoxDecoration(
                              color: msg.isUser
                                  ? AppColors.newPrimaryColor
                                      .withValues(alpha: 0.14)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  msg.text,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 12.5.sp,
                                    height: 1.35,
                                  ),
                                ),
                                if (!msg.isUser)
                                  AiResponseFeedbackBar(
                                    onHelpful: () =>
                                        context.read<AiHubCubit>().sendFeedback(
                                              userId: widget.userId,
                                              featureFlag: state.faqMode
                                                  ? 'ai_faq_auto_reply'
                                                  : 'ai_chat',
                                              rating: 'up',
                                              requestRef: msg.id,
                                            ),
                                    onNotHelpful: () =>
                                        context.read<AiHubCubit>().sendFeedback(
                                              userId: widget.userId,
                                              featureFlag: state.faqMode
                                                  ? 'ai_faq_auto_reply'
                                                  : 'ai_chat',
                                              rating: 'down',
                                              requestRef: msg.id,
                                            ),
                                    onSpeak: () =>
                                        widget.voiceService.speakArabic(msg.text),
                                    onReport: () async {
                                      final reason =
                                          await showAiReportResponseDialog(ctx);
                                      if (!ctx.mounted || reason == null) {
                                        return;
                                      }
                                      await ctx.read<AiHubCubit>().sendFeedback(
                                            userId: widget.userId,
                                            featureFlag: 'ai_chat',
                                            rating: 'report',
                                            requestRef: msg.id,
                                            reason: reason,
                                          );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 12.h),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      decoration: InputDecoration(
                        hintText: 'اكتب سؤالك هنا...',
                        hintStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.newPrimaryColor,
                    ),
                    onPressed: state.isSending ? null : () => _send(context),
                    icon: state.isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
