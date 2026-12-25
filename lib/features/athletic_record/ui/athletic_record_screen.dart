import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/di/dependency_injection.dart';
import 'package:team_ar/core/network/jwt_helper.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/app_constants.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/athletic_record/logic/athletic_record_cubit.dart';
import 'package:team_ar/features/athletic_record/logic/athletic_record_state.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/widgets/dialogs/add_coach_note_sheet.dart';
import 'package:team_ar/features/athletic_record/widgets/dialogs/daily_checkin_sheet.dart';
import 'package:team_ar/features/athletic_record/widgets/sections/body_metrics_tab_section.dart';
import 'package:team_ar/features/athletic_record/widgets/sections/coach_intelligence_header.dart';
import 'package:team_ar/features/athletic_record/widgets/sections/overview_tab_section.dart';
import 'package:team_ar/features/athletic_record/widgets/sections/prs_and_strength_tab_section.dart';
import 'package:team_ar/features/athletic_record/widgets/sections/workout_timeline_tab_section.dart';
import 'package:team_ar/features/chat/model/chat_user_model.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';
import 'package:team_ar/features/home/admin/repos/trainees_repository.dart';

class AthleticRecordScreen extends StatefulWidget {
  final TraineeModel? trainee;
  final bool isCoachView;

  const AthleticRecordScreen({
    super.key,
    this.trainee,
    this.isCoachView = false,
  });

  @override
  State<AthleticRecordScreen> createState() => _AthleticRecordScreenState();
}

class _AthleticRecordScreenState extends State<AthleticRecordScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _resolvedTraineeId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _initializeAndLoad();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _initializeAndLoad() async {
    String traineeId = widget.trainee?.id?.trim() ?? '';
    String traineeName = widget.trainee?.userName?.trim() ?? '';
    int? heightCm = widget.trainee?.long;
    double? initialWeight = widget.trainee?.weight?.toDouble();
    String? goal = widget.trainee?.aimOfJoin;

    if (traineeId.isEmpty) {
      traineeId =
          await SharedPreferencesHelper.getString(AppConstants.userId) ?? '';
      if (traineeId.isEmpty) {
        final token =
            await SharedPreferencesHelper.getString(AppConstants.token);
        if (token != null && token.isNotEmpty) {
          traineeId = JwtHelper.extractUserId(token) ?? '';
        }
      }
    }

    if (traineeName.isEmpty) {
      traineeName =
          await SharedPreferencesHelper.getString(AppConstants.userName) ??
              safeTr('common.hero', fallback: 'البطل');
    }

    if (widget.trainee == null && traineeId.isNotEmpty) {
      final cached =
          await getIt<TraineesRepository>().getCachedLoggedUser(traineeId);
      if (cached != null) {
        heightCm ??= cached.long;
        initialWeight ??= cached.weight?.toDouble();
        goal ??= cached.aimOfJoin;
        if (cached.userName?.trim().isNotEmpty == true) {
          traineeName = cached.userName!.trim();
        }
      }
    }

    if (!mounted) return;
    _resolvedTraineeId = traineeId;
    await context.read<AthleticRecordCubit>().loadRecord(
          traineeId: traineeId,
          traineeName: traineeName,
          heightCm: heightCm,
          initialWeightKg: initialWeight,
          goal: goal,
          includeLocalFoodScanner: !widget.isCoachView,
        );
  }

  Future<void> _openCheckinSheet(AthleticRecordLoaded loaded) async {
    final id = _resolvedTraineeId ?? loaded.summary.traineeId;
    if (id.isEmpty) return;
    await showDailyCheckinSheet(
      context: context,
      traineeId: id,
      initialWeightKg: loaded.summary.latestWeightKg,
      onSubmit: (checkin) =>
          context.read<AthleticRecordCubit>().saveBodyCheckin(checkin),
    );
  }

  Future<void> _openCoachNoteSheet() async {
    final coachId =
        await SharedPreferencesHelper.getString(AppConstants.userId) ?? 'admin';
    if (!mounted) return;
    await showAddCoachNoteSheet(
      context: context,
      onSubmit: (note, category) => context
          .read<AthleticRecordCubit>()
          .addCoachNote(note: note, category: category, coachId: coachId),
    );
  }

  void _openChatWithTrainee(AthleticRecordSummary summary) {
    Navigator.pushNamed(
      context,
      Routes.chat,
      arguments: ChatUserModel(
        id: widget.trainee?.id ?? summary.traineeId,
        userName: summary.traineeName,
        phoneNumber: widget.trainee?.phoneNumber ?? widget.trainee?.phone,
      ),
    );
  }

  void _openMasterProfile() {
    if (widget.trainee == null) return;
    Navigator.pushNamed(
      context,
      Routes.traineeMasterProfile,
      arguments: widget.trainee!,
    );
  }

  @override
  Widget build(BuildContext context) {
    context.locale;
    final traineeLabel = widget.trainee?.userName ??
        safeTr('common.trainee', fallback: 'المتدرب', context: context);
    final titleText = widget.isCoachView
        ? safeTr(
            'record.screenTitleCoach',
            fallback: 'السجل الرياضي • $traineeLabel',
            args: [traineeLabel],
            context: context,
          )
        : safeTr(
            'record.screenTitleTrainee',
            fallback: 'السجل الرياضي الذكي',
            context: context,
          );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF102E50),
        elevation: 0,
        leading: const AppBarBackButton(color: Colors.white),
        centerTitle: true,
        title: Text(
          titleText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15.5.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            tooltip: safeTr(
              'record.refreshTooltip',
              fallback: 'تحديث السجل',
              context: context,
            ),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: () => context.read<AthleticRecordCubit>().refresh(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          indicatorColor: Colors.amber,
          indicatorWeight: 3,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          labelStyle: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5.sp,
            fontWeight: FontWeight.bold,
          ),
          tabs: widget.isCoachView
              ? [
                  Tab(
                    text: safeTr('record.tabOverview',
                        fallback: 'الملخص', context: context),
                  ),
                  Tab(
                    text: safeTr('record.tabTimeline',
                        fallback: 'سجل التمارين', context: context),
                  ),
                  Tab(
                    text: safeTr('record.tabPrs',
                        fallback: 'الأرقام والقوة', context: context),
                  ),
                  Tab(
                    text: safeTr('record.tabMetrics',
                        fallback: 'القياسات والاستشفاء', context: context),
                  ),
                ]
              : [
                  Tab(
                    text: safeTr('record.tabTimeline',
                        fallback: 'سجل التمارين', context: context),
                  ),
                  Tab(
                    text: safeTr('record.tabPrs',
                        fallback: 'الأرقام والقوة', context: context),
                  ),
                  Tab(
                    text: safeTr('record.tabMetrics',
                        fallback: 'القياسات والاستشفاء', context: context),
                  ),
                  Tab(
                    text: safeTr('record.tabOverview',
                        fallback: 'الملخص', context: context),
                  ),
                ],
        ),
      ),
      body: BlocConsumer<AthleticRecordCubit, AthleticRecordState>(
        listener: (context, state) {
          if (state is AthleticRecordLoaded && state.toastMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  state.toastMessage!,
                  style: const TextStyle(fontFamily: 'Cairo'),
                ),
                duration: const Duration(seconds: 2),
              ),
            );
            context.read<AthleticRecordCubit>().clearToast();
          }
        },
        builder: (context, state) {
          return switch (state) {
            AthleticRecordInitial() || AthleticRecordLoading() => const Center(
                child: CircularProgressIndicator(
                  color: AppColors.newPrimaryColor,
                ),
              ),
            AthleticRecordError(message: final msg) => _ErrorView(
                message: msg,
                onRetry: _initializeAndLoad,
              ),
            AthleticRecordLoaded() => RefreshIndicator(
                onRefresh: () => context.read<AthleticRecordCubit>().refresh(),
                child: Column(
                  children: [
                    if (widget.isCoachView)
                      CoachIntelligenceHeader(
                        summary: state.summary,
                        onAddNoteTap: _openCoachNoteSheet,
                        onChatTap: () => _openChatWithTrainee(state.summary),
                        onEditPlanTap: _openMasterProfile,
                      ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: widget.isCoachView
                            ? [
                                OverviewTabSection(
                                  summary: state.summary,
                                  isCoachView: widget.isCoachView,
                                  onQuickCheckinTap: () =>
                                      _openCheckinSheet(state),
                                  onDeleteCoachNote: (id) => context
                                      .read<AthleticRecordCubit>()
                                      .deleteCoachNote(id),
                                ),
                                WorkoutTimelineTabSection(
                                  summary: state.summary,
                                  isCoachView: true,
                                ),
                                PrsAndStrengthTabSection(
                                  summary: state.summary,
                                  selectedExerciseName:
                                      state.selectedExerciseName,
                                  onSelectExercise: (name) => context
                                      .read<AthleticRecordCubit>()
                                      .selectExercise(name),
                                ),
                                BodyMetricsTabSection(
                                  summary: state.summary,
                                  isCoachView: widget.isCoachView,
                                  onAddCheckinTap: () =>
                                      _openCheckinSheet(state),
                                  onDeleteCheckin: (id) => context
                                      .read<AthleticRecordCubit>()
                                      .deleteBodyCheckin(id),
                                ),
                              ]
                            : [
                                WorkoutTimelineTabSection(
                                  summary: state.summary,
                                  isCoachView: false,
                                  onQuickCheckinTap: () =>
                                      _openCheckinSheet(state),
                                ),
                                PrsAndStrengthTabSection(
                                  summary: state.summary,
                                  selectedExerciseName:
                                      state.selectedExerciseName,
                                  onSelectExercise: (name) => context
                                      .read<AthleticRecordCubit>()
                                      .selectExercise(name),
                                ),
                                BodyMetricsTabSection(
                                  summary: state.summary,
                                  isCoachView: widget.isCoachView,
                                  onAddCheckinTap: () =>
                                      _openCheckinSheet(state),
                                  onDeleteCheckin: (id) => context
                                      .read<AthleticRecordCubit>()
                                      .deleteBodyCheckin(id),
                                ),
                                OverviewTabSection(
                                  summary: state.summary,
                                  isCoachView: widget.isCoachView,
                                  onQuickCheckinTap: () =>
                                      _openCheckinSheet(state),
                                  onDeleteCoachNote: (id) => context
                                      .read<AthleticRecordCubit>()
                                      .deleteCoachNote(id),
                                ),
                              ],
                      ),
                    ),
                  ],
                ),
              ),
          };
        },
      ),
      floatingActionButton:
          BlocBuilder<AthleticRecordCubit, AthleticRecordState>(
        builder: (context, state) {
          if (state is! AthleticRecordLoaded) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: state.isSaving
                ? null
                : () {
                    if (widget.isCoachView) {
                      _openCoachNoteSheet();
                    } else {
                      _openCheckinSheet(state);
                    }
                  },
            backgroundColor: widget.isCoachView
                ? const Color(0xFF102E50)
                : AppColors.newPrimaryColor,
            foregroundColor: Colors.white,
            icon: Icon(
              widget.isCoachView
                  ? Icons.edit_note_rounded
                  : Icons.add_chart_rounded,
            ),
            label: Text(
              widget.isCoachView
                  ? safeTr('record.fabAddNote',
                      fallback: 'إضافة توجيه', context: context)
                  : safeTr('record.fabLogToday',
                      fallback: 'تسجيل اليوم', context: context),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 52.sp, color: Colors.redAccent),
            SizedBox(height: 12.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14.sp,
                color: const Color(0xFF334155),
              ),
            ),
            SizedBox(height: 14.h),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                safeTr('common.retry',
                    fallback: 'إعادة المحاولة', context: context),
                style: const TextStyle(fontFamily: 'Cairo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
