import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/prefs/shared_pref_manager.dart';
import 'package:team_ar/core/routing/routes.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/home/admin/logic/trainees_cubit.dart';
import 'package:team_ar/features/home/admin/logic/trainees_state.dart';
import 'package:team_ar/features/home/admin/widget/admin_error_section.dart';
import 'package:team_ar/features/home/admin/widget/new_trainee_card.dart';
import 'package:team_ar/features/home/admin/widget/user_info_section.dart';
import 'package:team_ar/features/notification/services/push_notifications_services.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_feature_gate.dart';
import 'package:team_ar/features/ai_assistant/services/ai_feature_flags_service.dart';
import 'package:team_ar/features/follow_up/widgets/follow_up_section.dart';
import '../../../core/utils/app_assets.dart';
import '../../../core/utils/app_local_keys.dart';
import '../../../core/utils/safe_tr.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen>
    with WidgetsBindingObserver {
  int totalTrainees = 0;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<TraineeCubit>().getNewTrainees();
    FirebaseNotificationsServices.listenToTokenRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh when app comes back to foreground
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<TraineeCubit>().getNewTrainees();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.locale;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        centerTitle: false,
        title: Text(
          AppLocalKeys.home.tr(),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.black,
              ),
        ),
        leading: const SizedBox.shrink(),
        actions: [
          AiAnyFeatureGate(
            builder: (ctx) => IconButton(
              tooltip: 'المساعد الذكي',
              icon: Container(
                padding: EdgeInsets.all(7.r),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.primaryColor,
                  size: 20,
                ),
              ),
              onPressed: () {
                final st = ctx.read<TraineeCubit>().state;
                final list = st is TraineeSuccess ? st.trainees : const [];
                final mapped = list
                    .map((t) => {'id': t.id ?? '', 'name': t.name ?? t.userName ?? ''})
                    .where((m) => m['id']!.isNotEmpty)
                    .toList();
                final uid = AiFeatureFlagsService.instance.currentUserId ?? '';
                Navigator.pushNamed(
                  ctx,
                  Routes.aiAssistantHub,
                  arguments: {
                    'userId': uid,
                    'coachId': uid,
                    'isCoach': true,
                    'trainees': mapped,
                    'coachStats': {'active_trainees': mapped.length},
                  },
                );
              },
            ),
          ),
          IconButton(
            tooltip: safeTr(
              'homeUser.adminCameraTooltip',
              fallback: 'حاسبة السعرات بالكاميرا',
              context: context,
            ),
            icon: Container(
              padding: EdgeInsets.all(7.r),
              decoration: BoxDecoration(
                color: AppColors.newPrimaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: AppColors.newPrimaryColor,
                size: 20,
              ),
            ),
            onPressed: () {
              Navigator.pushNamed(context, Routes.foodScanner);
            },
          ),
          SizedBox(width: 8.w),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            context.read<TraineeCubit>().getNewTrainees(forceRefresh: true),
        child: BlocBuilder<TraineeCubit, TraineeState>(
          builder: (context, state) {
            final cubit = context.read<TraineeCubit>();
            isLoading = state is TraineeLoading;
            totalTrainees = state is TraineeSuccess ? state.trainees.length : 0;
            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Column(
                      children: [
                        SizedBox(height: 12.h),
                        Container(
                          width: double.infinity,
                          margin: EdgeInsets.symmetric(horizontal: 16.w),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.primaryColor,
                                AppColors.primaryColor.withValues(alpha: 0.85),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(24.r),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryColor
                                    .withValues(alpha: 0.25),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(22.r),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      AppLocalKeys.totalRequests.tr(),
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.9),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16.sp,
                                      ),
                                    ),
                                    Container(
                                      padding: EdgeInsets.all(8.r),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.15),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.insights_rounded,
                                        color: Colors.white,
                                        size: 20.sp,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 12.h),
                                isLoading
                                    ? const CircularProgressIndicator(
                                        color: Colors.white,
                                      )
                                    : Text(
                                        totalTrainees.toString(),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 34.sp,
                                        ),
                                      ),
                                SizedBox(height: 8.h),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8.r),
                                  child: ColorFiltered(
                                    colorFilter: const ColorFilter.mode(
                                      Colors.white,
                                      BlendMode.srcIn,
                                    ),
                                    child: Image.asset(
                                      AppAssets.progressWave,
                                      height: 45.h,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const FollowUpSection(),
                        SizedBox(height: 8.h),
                        const UserInfoSection(),
                        if (cubit.isShowingCachedData &&
                            state is TraineeSuccess)
                          AdminCachedDataBanner(
                            isRetrying: isLoading,
                            onRetry: () => cubit.getNewTrainees(
                              forceRefresh: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                ...state.maybeWhen(
                  loading: () => [
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primaryColor,
                        ),
                      ),
                    ),
                  ],
                  failure: (errorMessage) => [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: AdminNetworkErrorSection(
                        errorMessage: errorMessage,
                        isRetrying: isLoading,
                        isAuthError: cubit.lastErrorStatusCode == 401 ||
                            cubit.lastErrorStatusCode == 403,
                        onRetry: () => cubit.getNewTrainees(forceRefresh: true),
                        onReLogin: () async {
                          await AiFeatureFlagsService.instance.resetOnLogout();
                          await SharedPreferencesHelper.removeAll();
                          if (!context.mounted) return;
                          Navigator.pushNamedAndRemoveUntil(
                            context,
                            Routes.login,
                            (route) => false,
                          );
                        },
                      ),
                    ),
                  ],
                  success: (trainees) {
                    if (trainees.isEmpty) {
                      return [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                AppAssets.emptyPageEmpty,
                                height: 180.h,
                                width: 180.w,
                              ),
                              SizedBox(height: 16.h),
                              Text(
                                AppLocalKeys.noTrainees.tr(),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                        color: AppColors.black
                                            .withValues(alpha: .6),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16.sp),
                              ),
                            ],
                          ),
                        ),
                      ];
                    }
                    return [
                      SliverPadding(
                        padding: EdgeInsets.only(
                            left: 8.w, right: 8.w, top: 4.h, bottom: 20.h),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => NewTraineeCard(
                              trainee: trainees[index],
                            ),
                            childCount: trainees.length,
                          ),
                        ),
                      ),
                    ];
                  },
                  orElse: () => [
                    const SliverToBoxAdapter(child: SizedBox()),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
