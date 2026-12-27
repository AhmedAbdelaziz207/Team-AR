import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_faq_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_hub_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_insights_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_plans_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/screens/ai_chat_tab.dart';
import 'package:team_ar/features/ai_assistant/presentation/screens/ai_insights_tab.dart';
import 'package:team_ar/features/ai_assistant/presentation/screens/ai_plans_tab.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_reminder_schedule_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_submit_change_request_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/ai_assistant/services/ai_voice_service.dart';

/// Main coordinator screen for all 17 AI Assistant features.
/// Protected by fail-closed remote feature flags: if disabled, renders a clean
/// empty state with zero network requests.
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
  late String? _selectedTraineeId = widget.focusTraineeId;
  late String? _selectedTraineeName = widget.focusTraineeName;

  @override
  void dispose() {
    _voiceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flags = AiFeatureFlagsService.instance;
    if (!flags.isAnyEnabled(userId: widget.userId)) {
      return const Scaffold(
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
    final canFaqManage = widget.isCoach &&
        flags.isEnabled(AiFeatureFlag.faqAutoReply, userId: widget.userId);
    final canRemind = widget.isCoach &&
        (flags.isEnabled(AiFeatureFlag.workoutReminder, userId: widget.userId) ||
            flags.isEnabled(
              AiFeatureFlag.mealAppointmentReminder,
              userId: widget.userId,
            ));

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AiHubCubit(repo)),
        BlocProvider(create: (_) => AiInsightsCubit(repo)),
        BlocProvider(create: (_) => AiPlansCubit(repo)),
        BlocProvider(create: (_) => AiFaqCubit(repo)),
      ],
      child: Builder(
        builder: (ctx) => DefaultTabController(
          length: widget.isCoach ? 3 : 2,
          child: Scaffold(
            backgroundColor: const Color(0xFFF8FAFC),
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              leading: const AppBarBackButton(),
              title: Text(
                widget.isCoach ? 'المساعد الذكي للكابتن' : 'المساعد التدريبي',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: AppColors.black,
                ),
              ),
              actions: [
                if (widget.isCoach)
                  IconButton(
                    tooltip: 'مراجعة الـ 60 ثانية وبصمة الكابتن',
                    icon: const Icon(Icons.fact_check_outlined),
                    onPressed: () => Navigator.pushNamed(
                      ctx,
                      Routes.aiCoachDnaAndTriage,
                      arguments: {
                        'coachId': widget.coachId,
                        'trainees': widget.trainees,
                      },
                    ),
                  ),
                if (!widget.isCoach)
                  IconButton(
                    tooltip: 'إرسال طلب تعديل للكابتن',
                    icon: const Icon(Icons.edit_note_rounded),
                    onPressed: () => showAiSubmitChangeRequestDialog(
                      ctx,
                      coachId: widget.coachId,
                    ),
                  ),
                if (canFaqManage)
                  IconButton(
                    tooltip: 'إدارة الأسئلة المعتمدة',
                    icon: const Icon(Icons.menu_book_rounded),
                    onPressed: () => Navigator.pushNamed(
                      ctx,
                      Routes.aiFaqManager,
                      arguments: {'coachId': widget.coachId},
                    ),
                  ),
                if (canRemind)
                  IconButton(
                    tooltip: 'جدولة تذكير',
                    icon: const Icon(Icons.alarm_add_rounded),
                    onPressed: () async {
                      final req = await showAiReminderScheduleDialog(ctx);
                      if (!ctx.mounted || req == null) return;
                      await ctx.read<AiFaqCubit>().scheduleReminder(
                            coachId: widget.coachId,
                            traineeId: _selectedTraineeId ?? widget.userId,
                            type: req.type,
                            title: req.title,
                            body: req.body,
                            scheduledFor: req.when,
                          );
                    },
                  ),
              ],
              bottom: TabBar(
                labelColor: AppColors.newPrimaryColor,
                labelStyle: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                ),
                tabs: [
                  const Tab(text: 'المحادثة والبحث'),
                  const Tab(text: 'المتابعة والأرقام'),
                  if (widget.isCoach) const Tab(text: 'الخطط والصوت'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                AiChatTab(
                  userId: widget.userId,
                  coachId: widget.coachId,
                  isCoach: widget.isCoach,
                  voiceService: _voiceService,
                  trainees: widget.trainees,
                  onSelectTrainee: (picked) => setState(() {
                    _selectedTraineeId = picked.id;
                    _selectedTraineeName = picked.name;
                  }),
                ),
                AiInsightsTab(
                  userId: widget.userId,
                  isCoach: widget.isCoach,
                  focusTraineeId: _selectedTraineeId,
                  focusTraineeName: _selectedTraineeName,
                  trainees: widget.trainees,
                  coachStats: widget.coachStats,
                ),
                if (widget.isCoach)
                  AiPlansTab(
                    coachId: widget.coachId,
                    traineeId: _selectedTraineeId ?? '',
                    voiceService: _voiceService,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
