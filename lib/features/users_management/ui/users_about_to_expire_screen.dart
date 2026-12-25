import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/app_local_keys.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/utils/smart_search_helper.dart';
import 'package:team_ar/core/widgets/custom_text_form_field.dart';
import 'package:team_ar/features/home/admin/logic/trainees_cubit.dart';
import 'package:team_ar/features/home/admin/logic/trainees_state.dart';
import 'package:team_ar/features/home/admin/widget/admin_error_section.dart';
import 'package:team_ar/features/users_management/widget/user_status_card.dart';
import '../../../core/routing/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_assets.dart';
import '../../../core/widgets/app_bar_back_button.dart';

class UsersAboutToExpireScreen extends StatefulWidget {
  const UsersAboutToExpireScreen({super.key});

  @override
  State<UsersAboutToExpireScreen> createState() =>
      _UsersAboutToExpireScreenState();
}

class _UsersAboutToExpireScreenState extends State<UsersAboutToExpireScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    context.read<TraineeCubit>().getUsersAboutToExpired();
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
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
        centerTitle: true,
        leading: const AppBarBackButton(),
        title: Text(
          AppLocalKeys.usersAboutToExpire.tr(),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.black,
                fontSize: 21.sp,
              ),
        ),
      ),
      body: BlocBuilder<TraineeCubit, TraineeState>(
        builder: (context, state) {
          final cubit = context.read<TraineeCubit>();
          final isLoading = state is TraineeLoading;
          return RefreshIndicator(
            onRefresh: () => cubit.getUsersAboutToExpired(),
            child: Column(
              children: [
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  padding: EdgeInsets.all(14.r),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded,
                          color: Colors.orange[800], size: 28.sp),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Text(
                          "هذه القائمة تعرض الأعضاء الذين اقترب موعد انتهاء باقتهم أو انتهت بالفعل لتسهيل متابعتهم وتجديد اشتراكاتهم.",
                          style: TextStyle(
                            color: Colors.orange[900],
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (cubit.isShowingCachedData && state is TraineeSuccess)
                  AdminCachedDataBanner(
                    isRetrying: isLoading,
                    onRetry: () => cubit.getUsersAboutToExpired(),
                  ),
                SizedBox(height: 8.h),
                if (state is TraineeLoading)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: const LinearProgressIndicator(
                        color: AppColors.primaryColor),
                  ),
                if (state is TraineeSuccess && state.trainees.isNotEmpty) ...[
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: CustomTextFormField(
                      controller: _searchController,
                      hintText: AppLocalKeys.searchByName.tr(),
                      prefixIcon: Icons.search_rounded,
                      suffixIcon:
                          _searchQuery.isNotEmpty ? Icons.close_rounded : null,
                      onSuffixTap: _searchQuery.isNotEmpty
                          ? () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            }
                          : null,
                      isAdmin: true,
                      iconColor: AppColors.primaryColor,
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final filtered = state.trainees.where((t) {
                          return SmartSearchHelper.matchesAnyField(
                            _searchQuery,
                            [
                              t.userName,
                              t.name,
                              t.phone,
                              t.phoneNumber,
                              t.email,
                            ],
                          );
                        }).toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Text(
                              safeTr(
                                'chat.noSearchMatches',
                                fallback: 'لا توجد نتائج بحث مطابقة',
                                context: context,
                              ),
                              style: TextStyle(
                                color: AppColors.black.withValues(alpha: 0.7),
                                fontWeight: FontWeight.bold,
                                fontSize: 15.sp,
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          itemCount: filtered.length,
                          padding: EdgeInsets.only(top: 4.h, bottom: 20.h),
                          itemBuilder: (context, index) => InkWell(
                            onTap: () {
                              Navigator.pushNamed(
                                context,
                                Routes.userInfo,
                                arguments: filtered[index],
                              );
                            },
                            child: UserStatusCard(
                              firstName: filtered[index].userName ?? "",
                              isActive: (filtered[index].remindDays ?? 0) > 0,
                              currentDays: filtered[index].remindDays ?? 0,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (state is TraineeSuccess && state.trainees.isEmpty)
                  Expanded(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      children: [
                        SizedBox(height: 60.h),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              AppAssets.emptyPageEmpty,
                              height: 180.h,
                              width: 180.w,
                            ),
                            SizedBox(height: 16.h),
                            Text(
                              "لا يوجد أعضاء اقترب انتهاء اشتراكاتهم حالياً",
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color:
                                        AppColors.black.withValues(alpha: .6),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16.sp,
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (state is TraineeFailure)
                  Expanded(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      children: [
                        SizedBox(height: 60.h),
                        AdminNetworkErrorSection(
                          errorMessage: state.errorMessage,
                          isRetrying: isLoading,
                          isAuthError: cubit.lastErrorStatusCode == 401 ||
                              cubit.lastErrorStatusCode == 403,
                          onRetry: () => cubit.getUsersAboutToExpired(),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
