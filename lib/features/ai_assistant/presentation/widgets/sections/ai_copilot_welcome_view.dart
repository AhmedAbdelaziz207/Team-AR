import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';

class _QuickPromptItem {
  final IconData icon;
  final String title;
  final String prompt;
  const _QuickPromptItem(this.icon, this.title, this.prompt);
}

/// Role-aware, zero-clutter welcome view replacing the 3-tab wall.
/// Adapts greeting and 4 smart one-tap actions dynamically to:
/// 1) Coach general (team overview, alerts, revenue, pick trainee)
/// 2) Coach with focused trainee (workout, nutrition, adherence, reply draft)
/// 3) Trainee personal coach (adherence, meal idea, exercise help, tips)
class AiCopilotWelcomeView extends StatelessWidget {
  final bool isCoach;
  final String displayName;
  final int teamCount;
  final AiTraineeProfileSummary? selectedTrainee;
  final ValueChanged<String> onPromptTap;

  const AiCopilotWelcomeView({
    super.key,
    required this.isCoach,
    required this.displayName,
    required this.teamCount,
    this.selectedTrainee,
    required this.onPromptTap,
  });

  List<_QuickPromptItem> _prompts() {
    if (isCoach && selectedTrainee != null) {
      final n = selectedTrainee!.name;
      return [
        _QuickPromptItem(
          Icons.insights_rounded,
          'لخّص التزام $n',
          'لخّص التزام $n وقارن آخر أسبوعين',
        ),
        _QuickPromptItem(
          Icons.fitness_center_rounded,
          'خطة تمرين على ملفه',
          'ابني خطة تمرين مناسبة لملف $n',
        ),
        _QuickPromptItem(
          Icons.restaurant_menu_rounded,
          'خطة تغذية ببياناته الحقيقية',
          'ابني خطة تغذية على بيانات $n الحقيقية',
        ),
        _QuickPromptItem(
          Icons.chat_outlined,
          'رسالة متابعة بأسلوبي',
          'اقترح رسالة متابعة جاهزة لـ $n بأسلوبي',
        ),
      ];
    }
    if (isCoach) {
      return const [
        _QuickPromptItem(
          Icons.notifications_active_outlined,
          'مين محتاج متابعة دلوقتي؟',
          'مين المتدربين المتوقفين أو المحتاجين متابعة دلوقتي؟',
        ),
        _QuickPromptItem(
          Icons.assessment_outlined,
          'ملخص أداء الفريق',
          'اعرضلي ملخص أداء الفريق هذا الأسبوع',
        ),
        _QuickPromptItem(
          Icons.payments_outlined,
          'أرقام واشتراكات الشهر',
          'كام دخل الشهر ده وإحصائيات المتدربين؟',
        ),
        _QuickPromptItem(
          Icons.edit_calendar_outlined,
          'جهّز خطة لمتدرب',
          'عايز أبني خطة تغذية أو تمرين لمتدرب',
        ),
      ];
    }
    return const [
      _QuickPromptItem(
        Icons.insights_rounded,
        'ملخص التزامي الأسبوعي',
        'لخّص التزامي ومقارنتي بالأسبوع اللي فات',
      ),
      _QuickPromptItem(
        Icons.restaurant_outlined,
        'اقترح وجبة تناسب هدفي',
        'اقترح لي وجبة عملية مناسبة لسعراتي وهدفي اليوم',
      ),
      _QuickPromptItem(
        Icons.swap_horiz_rounded,
        'بديل لتمرين بدون أدوات',
        'محتاج بديل لتمرين الصدر بوزن الجسم أو الدمبل',
      ),
      _QuickPromptItem(
        Icons.bolt_rounded,
        'نصيحة لتحسين تمريني',
        'إزاي أحسن أدائي واستشفائي الأسبوع ده؟',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final cleanName = displayName.trim();
    final greeting = isCoach
        ? 'أهلاً يا كابتن${cleanName.isNotEmpty && cleanName != 'كابتن' ? ' $cleanName' : ''}'
        : 'أهلاً${cleanName.isNotEmpty ? ' يا $cleanName' : ''}';
    final subtitle = isCoach
        ? (selectedTrainee != null
            ? 'مركز الآن على «${selectedTrainee!.name}» (${selectedTrainee!.shortMeta}).'
            : 'أنا مساعدك الإداري والتدريبي — مرتبط بفريقك ($teamCount متدرب). اسألني مباشرة عن أي متدرب أو رقم أو خطة.')
        : 'أنا كوتشك الشخصي — عارف هدفك وخطتك وبساعدك في تمرينك والتزامك.';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16.w, 24.h, 16.w, 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 56.r,
              height: 56.r,
              decoration: BoxDecoration(
                color: AiCopilotTokens.primarySoft,
                shape: BoxShape.circle,
                border: Border.all(color: AiCopilotTokens.primaryBorder),
              ),
              child: Icon(
                isCoach ? Icons.auto_awesome_rounded : Icons.support_agent_rounded,
                color: AiCopilotTokens.primary,
                size: 28.sp,
              ),
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            greeting,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 19.sp,
              fontWeight: FontWeight.w800,
              color: AiCopilotTokens.inkPrimary,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5.sp,
              height: 1.5,
              color: AiCopilotTokens.inkSecondary,
            ),
          ),
          SizedBox(height: 20.h),
          ..._prompts().map(
            (item) => Padding(
              padding: EdgeInsets.only(bottom: 10.h),
              child: CopilotCard(
                padding: EdgeInsets.zero,
                child: InkWell(
                  onTap: () => onPromptTap(item.prompt),
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                    child: Row(
                      children: [
                        Container(
                          width: 34.r,
                          height: 34.r,
                          decoration: BoxDecoration(
                            color: AiCopilotTokens.primarySoft,
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            item.icon,
                            color: AiCopilotTokens.primary,
                            size: 18.sp,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: AiCopilotTokens.inkPrimary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 14,
                          color: AiCopilotTokens.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
