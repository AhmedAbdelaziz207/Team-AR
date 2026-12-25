import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/config/ai_feature_flags_config.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_insights_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_metric_result_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_priority_alert_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_trainee_status_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_week_comparison_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_weekly_summary_card.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';

/// Tab housing Features 7, 8, 9, 10, and 15 (all numbers computed server-side).
class AiInsightsTab extends StatefulWidget {
  final String userId;
  final bool isCoach;
  final String? focusTraineeId;
  final String? focusTraineeName;
  final List<Map<String, String>> trainees;
  final Map<String, Object?> coachStats;

  const AiInsightsTab({
    super.key,
    required this.userId,
    required this.isCoach,
    this.focusTraineeId,
    this.focusTraineeName,
    this.trainees = const [],
    this.coachStats = const {},
  });

  @override
  State<AiInsightsTab> createState() => _AiInsightsTabState();
}

class _AiInsightsTabState extends State<AiInsightsTab> {
  final TextEditingController _metricCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _metricCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    final cubit = context.read<AiInsightsCubit>();
    if (widget.isCoach) {
      cubit.loadCoachOverview(
        userId: widget.userId,
        trainees: widget.trainees,
        focusTraineeId: widget.focusTraineeId,
        focusTraineeName: widget.focusTraineeName,
      );
    } else {
      cubit.loadTraineeInsights(
        userId: widget.userId,
        traineeId: widget.userId,
        traineeName: widget.focusTraineeName ?? 'أدائي',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final flags = AiFeatureFlagsService.instance;
    final showMetrics = widget.isCoach && flags.isEnabled(AiFeatureFlag.metricsQa);
    final showAlerts =
        widget.isCoach && flags.isEnabled(AiFeatureFlag.priorityAlerts);
    final showSummary = flags.isEnabled(AiFeatureFlag.weeklySummary);
    final showStatus = flags.isEnabled(AiFeatureFlag.traineeStatusCard);
    final showCompare = flags.isEnabled(AiFeatureFlag.compareWeeks);

    return BlocBuilder<AiInsightsCubit, AiInsightsState>(
      builder: (context, state) {
        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            padding: EdgeInsets.all(12.r),
            children: [
              if (state.isLoading) const AiLoadingSkeleton(rows: 3),
              if (state.errorMessage != null) ...[
                AiErrorRetryCard(
                  message: state.errorMessage!,
                  onRetry: _refresh,
                ),
                SizedBox(height: 10.h),
              ],
              if (showMetrics) ...[
                Text(
                  'اسأل عن أرقام التطبيق',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6.h),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _metricCtrl,
                        decoration: InputDecoration(
                          hintText: 'مثال: كام متدرب جديد أو دخل الشهر؟',
                          hintStyle:
                              TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.newPrimaryColor,
                      ),
                      onPressed: state.isAskingMetric
                          ? null
                          : () {
                              final q = _metricCtrl.text.trim();
                              if (q.isEmpty) return;
                              context.read<AiInsightsCubit>().askMetric(
                                    userId: widget.userId,
                                    question: q,
                                    coachStats: widget.coachStats,
                                  );
                            },
                      child: const Text(
                        'اسأل',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                if (state.metricResult != null) ...[
                  SizedBox(height: 8.h),
                  AiMetricResultCard(metric: state.metricResult!),
                ],
                SizedBox(height: 14.h),
              ],
              if (showSummary && state.weeklySummary != null) ...[
                AiWeeklySummaryCard(summary: state.weeklySummary!),
                SizedBox(height: 12.h),
              ],
              if (showStatus && state.status != null) ...[
                AiTraineeStatusCard(data: state.status!),
                SizedBox(height: 12.h),
              ],
              if (showCompare && state.comparison != null) ...[
                AiWeekComparisonCard(data: state.comparison!),
                SizedBox(height: 12.h),
              ],
              if (showAlerts) ...[
                Text(
                  'أولويات المتابعة',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8.h),
                if (state.alerts.isEmpty && !state.isLoading)
                  const AiEmptyCard(
                    icon: Icons.verified_outlined,
                    title: 'كل المتدربين منتظمون حالياً',
                    subtitle: 'لا توجد حالات غياب أو توقف تحتاج تدخلاً فورياً.',
                  )
                else
                  ...state.alerts.map(
                    (a) => Padding(
                      padding: EdgeInsets.only(bottom: 8.h),
                      child: AiPriorityAlertCard(alert: a),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
