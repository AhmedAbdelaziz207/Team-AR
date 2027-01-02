import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_copilot_plan_cards.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_metric_result_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_priority_alert_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_trainee_status_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_week_comparison_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_weekly_summary_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';

class AiCopilotInlineCardView extends StatelessWidget {
  final String messageId;
  final AiCopilotInlineCard card;
  final String? selectedTraineeId;
  final String? selectedTraineeName;
  final bool isMutating;
  final ValueChanged<AiTraineeLookupMatch> onPickTraineeByMatch;
  final ValueChanged<AiPriorityAlertItem> onTapAlert;
  final VoidCallback onOpenTraineePicker;
  final ValueChanged<String> onEditPlanParams;
  final void Function(AiWorkoutPlanDraft draft, String? traineeId)
      onCommitWorkout;
  final void Function(AiNutritionPlanDraft draft, String? traineeId)
      onCommitNutrition;
  final ValueChanged<AiPlanDiffRevision> onApplyRevision;
  final ValueChanged<AiPlanDiffRevision> onUndoRevision;

  const AiCopilotInlineCardView({
    super.key,
    required this.messageId,
    required this.card,
    this.selectedTraineeId,
    this.selectedTraineeName,
    required this.isMutating,
    required this.onPickTraineeByMatch,
    required this.onTapAlert,
    required this.onOpenTraineePicker,
    required this.onEditPlanParams,
    required this.onCommitWorkout,
    required this.onCommitNutrition,
    required this.onApplyRevision,
    required this.onUndoRevision,
  });

  @override
  Widget build(BuildContext context) {
    return switch (card) {
      CopilotAlertsCard(:final alerts) => Column(
          children: alerts
              .take(8)
              .map(
                (a) => Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: AiPriorityAlertCard(
                    alert: a,
                    onTap: () => onTapAlert(a),
                  ),
                ),
              )
              .toList(),
        ),
      CopilotWeeklySummaryCard(:final summary) =>
        AiWeeklySummaryCard(summary: summary),
      CopilotMetricCard(:final metric) => AiMetricResultCard(metric: metric),
      CopilotTraineeStatusCard(:final status, :final comparison) => Column(
          children: [
            AiTraineeStatusCard(data: status),
            if (comparison != null) ...[
              SizedBox(height: 8.h),
              AiWeekComparisonCard(data: comparison),
            ],
          ],
        ),
      CopilotDisambiguateCard(:final matches) => Wrap(
          spacing: 8.w,
          runSpacing: 6.h,
          children: matches
              .map(
                (m) => ActionChip(
                  backgroundColor: AiCopilotTokens.primarySoft,
                  side: const BorderSide(color: AiCopilotTokens.primaryBorder),
                  label: Text(
                    m.name,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: AiCopilotTokens.primary,
                    ),
                  ),
                  onPressed: () => onPickTraineeByMatch(m),
                ),
              )
              .toList(),
        ),
      final CopilotWorkoutDraftCard w => AiCopilotWorkoutCardView(
          messageId: messageId,
          data: w,
          fallbackTraineeId: selectedTraineeId,
          fallbackTraineeName: selectedTraineeName,
          isMutating: isMutating,
          onEditParams: () => onEditPlanParams('workout'),
          onCommit: () => onCommitWorkout(w.draft, w.traineeId),
        ),
      final CopilotNutritionDraftCard n => AiCopilotNutritionCardView(
          data: n,
          fallbackTraineeId: selectedTraineeId,
          fallbackTraineeName: selectedTraineeName,
          isMutating: isMutating,
          onEditParams: () => onEditPlanParams('nutrition'),
          onCommit: () => onCommitNutrition(n.draft, n.traineeId),
        ),
      final CopilotMissingPlanInputsCard m => AiCopilotMissingInputsCardView(
          data: m,
          onPickTrainee: onOpenTraineePicker,
          onFillManually: () => onEditPlanParams(m.planType),
        ),
      final CopilotPlanDiffCard d => AiCopilotDiffCardView(
          data: d,
          isMutating: isMutating,
          onConfirm: () => onApplyRevision(d.revision),
          onUndo: () => onUndoRevision(d.revision),
        ),
      CopilotReplySuggestionsCard(:final replies) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: replies
              .map(
                (r) => Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: CopilotCard(
                    padding: EdgeInsets.all(10.r),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.tone,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 10.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: AiCopilotTokens.primary,
                                ),
                              ),
                              Text(
                                r.text,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 12.sp,
                                  color: AiCopilotTokens.inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'نسخ',
                          icon: const Icon(
                            Icons.copy_rounded,
                            size: 18,
                            color: AiCopilotTokens.primary,
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: r.text));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'تم نسخ الرسالة — الصقها في الشات وأرسلها.',
                                  style: TextStyle(fontFamily: 'Cairo'),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      CopilotAlternativesCard(:final alternatives) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: alternatives
              .map(
                (ex) => Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: CopilotCard(
                    padding: EdgeInsets.all(10.r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ex.nameAr,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                            color: AiCopilotTokens.inkPrimary,
                          ),
                        ),
                        if (ex.reasonAr != null && ex.reasonAr!.isNotEmpty)
                          Text(
                            ex.reasonAr!,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.sp,
                              color: AiCopilotTokens.inkSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
    };
  }
}
