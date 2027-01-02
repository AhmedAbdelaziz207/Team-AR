import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_copilot_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_faq_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_copilot_inline_cards.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_copilot_message_bubble.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_plan_params_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_reminder_schedule_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_report_response_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_submit_change_request_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_trainee_picker_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_voice_command_sheet.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_composer.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_welcome_view.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_voice_service.dart';

/// Unified Role-Aware Copilot screen (replaces the old fragmented 3-tab wall).
/// Strictly Arabic RTL Light-Theme matching Team-AR's 10/10 Nutrition Camera.
class AiAssistantHubScreen extends StatefulWidget {
  final String userId;
  final String coachId;
  final bool isCoach;
  final String? focusTraineeId;
  final String? focusTraineeName;
  final List<Map<String, String>> trainees;
  final Map<String, Object?> coachStats;

  const AiAssistantHubScreen({
    super.key,
    required this.userId,
    required this.coachId,
    required this.isCoach,
    this.focusTraineeId,
    this.focusTraineeName,
    this.trainees = const [],
    this.coachStats = const {},
  });

  @override
  State<AiAssistantHubScreen> createState() => _AiAssistantHubScreenState();
}

class _AiAssistantHubScreenState extends State<AiAssistantHubScreen> {
  final AiVoiceService _voiceService = AiVoiceService();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _voiceService.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(BuildContext ctx, [String? overrideText]) async {
    final text = (overrideText ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (overrideText == null) _inputCtrl.clear();
    await ctx.read<AiCopilotCubit>().sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _openVoice(BuildContext ctx) async {
    final transcript = await showAiVoiceCommandSheet(
      ctx,
      voiceService: _voiceService,
    );
    if (!ctx.mounted || transcript == null || transcript.trim().isEmpty) return;
    await _send(ctx, transcript.trim());
  }

  Future<void> _openTraineePicker(BuildContext ctx) async {
    final cubit = ctx.read<AiCopilotCubit>();
    final picked = await showAiTraineePickerSheet(
      ctx,
      trainees: cubit.state.trainees,
      selectedTraineeId: cubit.state.selectedTrainee?.id,
    );
    if (!ctx.mounted || picked == null) return;
    cubit.selectTrainee(picked);
  }

  Future<void> _openPlanParams(BuildContext ctx, String planType) async {
    final cubit = ctx.read<AiCopilotCubit>();
    final input = await showAiPlanParamsSheet(
      ctx,
      planType: planType,
      trainee: cubit.state.selectedTrainee,
    );
    if (!ctx.mounted || input == null) return;
    await cubit.generateCustomPlan(
      planType: input.planType,
      goal: input.goal,
      weightKg: input.weightKg,
      daysPerWeek: input.daysPerWeek,
      level: input.level,
      equipment: input.equipment,
      restrictions: input.restrictions,
    );
    _scrollToBottom();
  }

  Future<void> _handleMenu(BuildContext ctx, String value) async {
    final cubit = ctx.read<AiCopilotCubit>();
    switch (value) {
      case 'triage':
        await Navigator.pushNamed(
          ctx,
          Routes.aiCoachDnaAndTriage,
          arguments: {
            'coachId': widget.coachId,
            'trainees': cubit.state.trainees
                .map((t) => {'id': t.id, 'name': t.name})
                .toList(),
          },
        );
      case 'faq':
        await Navigator.pushNamed(
          ctx,
          Routes.aiFaqManager,
          arguments: {'coachId': widget.coachId},
        );
      case 'reminder':
        final req = await showAiReminderScheduleDialog(ctx);
        if (!ctx.mounted || req == null) return;
        await ctx.read<AiFaqCubit>().scheduleReminder(
              coachId: widget.coachId,
              traineeId: cubit.state.selectedTrainee?.id ?? widget.userId,
              type: req.type,
              title: req.title,
              body: req.body,
              scheduledFor: req.when,
            );
      case 'change_request':
        await showAiSubmitChangeRequestDialog(ctx, coachId: widget.coachId);
      case 'reset':
        cubit.resetChat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final flags = AiFeatureFlagsService.instance;
    if (!flags.isAnyEnabled(userId: widget.userId)) {
      return const Scaffold(
        backgroundColor: AiCopilotTokens.canvas,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: AiEmptyCard(
              icon: Icons.lock_outline_rounded,
              title: 'الميزة غير مفعلة حالياً',
              subtitle: 'يمكن تفعيلها لاحقاً من لوحة التحكم دون تحديث التطبيق.',
            ),
          ),
        ),
      );
    }

    final repo = getIt<AiAssistantRepository>();
    final initialTrainee = (widget.focusTraineeId?.trim().isNotEmpty ?? false)
        ? AiTraineeProfileSummary(
            id: widget.focusTraineeId!.trim(),
            name: (widget.focusTraineeName?.trim().isNotEmpty ?? false)
                ? widget.focusTraineeName!.trim()
                : 'المتدرب',
          )
        : null;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => AiCopilotCubit(
            repo,
            userId: widget.userId,
            coachId: widget.coachId,
            isCoach: widget.isCoach,
            initialTrainee: initialTrainee,
          )..initialize(
              focusTraineeId: widget.focusTraineeId,
              initialBriefs: widget.trainees,
              initialStats: widget.coachStats,
            ),
        ),
        BlocProvider(create: (_) => AiFaqCubit(repo)),
      ],
      child: BlocConsumer<AiCopilotCubit, AiCopilotState>(
        listenWhen: (p, c) => p.messages.length != c.messages.length,
        listener: (_, __) => _scrollToBottom(),
        builder: (ctx, state) {
          final cubit = ctx.read<AiCopilotCubit>();
          final showTraineeFaq = !widget.isCoach &&
              state.coachHasFaqs &&
              flags.isEnabled(AiFeatureFlag.faqAutoReply, userId: widget.userId);
          final subtitle = widget.isCoach
              ? (state.selectedTrainee != null
                  ? 'ملف: ${state.selectedTrainee!.name}'
                  : (state.isInitializing
                      ? 'جارٍ تحميل بيانات فريقك...'
                      : 'فريقك: ${state.trainees.length} متدرب'))
              : 'مرتبط بملفك وخطتك';

          return Scaffold(
            backgroundColor: AiCopilotTokens.canvas,
            appBar: AppBar(
              backgroundColor: AiCopilotTokens.surface,
              elevation: 0,
              scrolledUnderElevation: 0.5,
              leading: const AppBarBackButton(),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.isCoach ? 'مساعد الكابتن' : 'كوتشك الشخصي',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15.5.sp,
                      fontWeight: FontWeight.w800,
                      color: AiCopilotTokens.inkPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5.sp,
                      color: state.selectedTrainee != null
                          ? AiCopilotTokens.primary
                          : AiCopilotTokens.inkMuted,
                      fontWeight: state.selectedTrainee != null
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
              actions: [
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AiCopilotTokens.inkPrimary,
                  ),
                  onSelected: (v) => _handleMenu(ctx, v),
                  itemBuilder: (_) => [
                    if (widget.isCoach) ...[
                      const PopupMenuItem(
                        value: 'triage',
                        child: Text(
                          'مراجعة الجمعة وبصمة الكابتن',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'faq',
                        child: Text(
                          'إدارة الأسئلة المعتمدة (FAQ)',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'reminder',
                        child: Text(
                          'جدولة تذكير للمتدرب',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    ] else
                      const PopupMenuItem(
                        value: 'change_request',
                        child: Text(
                          'إرسال طلب تعديل للكابتن',
                          style: TextStyle(fontFamily: 'Cairo'),
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'reset',
                      child: Text(
                        'محادثة جديدة',
                        style: TextStyle(fontFamily: 'Cairo'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            body: Column(
              children: [
                if (widget.isCoach)
                  _TraineeContextStrip(
                    selected: state.selectedTrainee,
                    teamCount: state.trainees.length,
                    onPick: () => _openTraineePicker(ctx),
                    onClear: cubit.clearSelectedTrainee,
                  ),
                if (state.errorMessage != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
                    child: AiErrorRetryCard(message: state.errorMessage!),
                  ),
                Expanded(
                  child: state.messages.isEmpty
                      ? AiCopilotWelcomeView(
                          isCoach: widget.isCoach,
                          displayName: state.displayName,
                          teamCount: state.trainees.length,
                          selectedTrainee: state.selectedTrainee,
                          onPromptTap: (p) => _send(ctx, p),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 8.h),
                          itemCount: state.messages.length,
                          itemBuilder: (_, i) {
                            final msg = state.messages[i];
                            return AiCopilotMessageBubble(
                              message: msg,
                              onHelpful: () => cubit.sendFeedback(
                                featureFlag: msg.intent,
                                rating: 'up',
                                requestRef: msg.id,
                              ),
                              onNotHelpful: () => cubit.sendFeedback(
                                featureFlag: msg.intent,
                                rating: 'down',
                                requestRef: msg.id,
                              ),
                              onSpeak: () =>
                                  _voiceService.speakArabic(msg.text),
                              onReport: () async {
                                final reason =
                                    await showAiReportResponseDialog(ctx);
                                if (!ctx.mounted || reason == null) return;
                                await cubit.sendFeedback(
                                  featureFlag: msg.intent,
                                  rating: 'report',
                                  requestRef: msg.id,
                                  reason: reason,
                                );
                              },
                              inlineCard: msg.card == null
                                  ? null
                                  : AiCopilotInlineCardView(
                                      messageId: msg.id,
                                      card: msg.card!,
                                      selectedTraineeId:
                                          state.selectedTrainee?.id,
                                      selectedTraineeName:
                                          state.selectedTrainee?.name,
                                      isMutating: state.isMutating,
                                      onPickTraineeByMatch: (match) {
                                        final full = state.trainees
                                            .where((t) => t.id == match.id)
                                            .firstOrNull;
                                        cubit.selectTrainee(
                                          full ??
                                              AiTraineeProfileSummary(
                                                id: match.id,
                                                name: match.name,
                                              ),
                                        );
                                        _send(ctx, 'لخّص التزام ${match.name}');
                                      },
                                      onTapAlert: (alert) {
                                        final full = state.trainees
                                            .where(
                                                (t) => t.id == alert.traineeId)
                                            .firstOrNull;
                                        cubit.selectTrainee(
                                          full ??
                                              AiTraineeProfileSummary(
                                                id: alert.traineeId,
                                                name: alert.traineeName,
                                              ),
                                        );
                                        _send(
                                          ctx,
                                          'اقترح رسالة متابعة لـ ${alert.traineeName} بأسلوبي',
                                        );
                                      },
                                      onOpenTraineePicker: () =>
                                          _openTraineePicker(ctx),
                                      onEditPlanParams: (t) =>
                                          _openPlanParams(ctx, t),
                                      onCommitWorkout: (draft, tid) =>
                                          cubit.commitWorkout(
                                        messageId: msg.id,
                                        draft: draft,
                                        traineeId: tid,
                                      ),
                                      onCommitNutrition: (draft, tid) =>
                                          cubit.commitNutrition(
                                        messageId: msg.id,
                                        draft: draft,
                                        traineeId: tid,
                                      ),
                                      onApplyRevision: (rev) =>
                                          cubit.applyRevision(
                                        messageId: msg.id,
                                        revision: rev,
                                      ),
                                      onUndoRevision: (rev) =>
                                          cubit.undoRevision(
                                        messageId: msg.id,
                                        revision: rev,
                                      ),
                                    ),
                            );
                          },
                        ),
                ),
                AiCopilotComposer(
                  controller: _inputCtrl,
                  isCoach: widget.isCoach,
                  isSending: state.isSending,
                  showFaqToggle: showTraineeFaq,
                  faqMode: state.faqMode,
                  onToggleFaq: cubit.toggleFaqMode,
                  onSend: () => _send(ctx),
                  onVoiceTap: () => _openVoice(ctx),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TraineeContextStrip extends StatelessWidget {
  final AiTraineeProfileSummary? selected;
  final int teamCount;
  final VoidCallback onPick;
  final VoidCallback onClear;

  const _TraineeContextStrip({
    required this.selected,
    required this.teamCount,
    required this.onPick,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final has = selected != null;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
      decoration: const BoxDecoration(
        color: AiCopilotTokens.surface,
        border: Border(bottom: BorderSide(color: AiCopilotTokens.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AiCopilotTokens.pillRadius),
              onTap: onPick,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: has
                      ? AiCopilotTokens.primarySoft
                      : AiCopilotTokens.canvas,
                  borderRadius:
                      BorderRadius.circular(AiCopilotTokens.pillRadius),
                  border: Border.all(
                    color: has
                        ? AiCopilotTokens.primaryBorder
                        : AiCopilotTokens.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      has ? Icons.person_rounded : Icons.person_add_alt_1_rounded,
                      size: 16.sp,
                      color: has
                          ? AiCopilotTokens.primary
                          : AiCopilotTokens.inkSecondary,
                    ),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(
                        has
                            ? '${selected!.name} (${selected!.shortMeta})'
                            : 'اختيار متدرب للتركيز ($teamCount)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                          color: has
                              ? AiCopilotTokens.primary
                              : AiCopilotTokens.inkSecondary,
                        ),
                      ),
                    ),
                    if (!has)
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AiCopilotTokens.inkMuted,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (has) ...[
            SizedBox(width: 6.w),
            IconButton(
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              tooltip: 'إلغاء التركيز والعودة للفريق كامل',
              onPressed: onClear,
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: AiCopilotTokens.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
