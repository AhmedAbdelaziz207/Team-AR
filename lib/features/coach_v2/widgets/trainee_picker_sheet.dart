import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/utils/smart_search_helper.dart';
import 'package:team_ar/features/home/admin/data/trainee_model.dart';

/// Interactive coach trainee picker bottom sheet with normalized Arabic/English
/// multi-word search, live async hydration, clear button, and retry fallback.
Future<void> showCoachTraineePickerSheet({
  required BuildContext context,
  required String title,
  required ValueListenable<List<TraineeModel>> traineesListenable,
  required ValueListenable<bool> isLoadingListenable,
  required Future<void> Function() onRetry,
  required ImageProvider? Function(String?) imageProviderBuilder,
  required ValueChanged<TraineeModel> onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (ctx) => _CoachTraineePickerContent(
      title: title,
      traineesListenable: traineesListenable,
      isLoadingListenable: isLoadingListenable,
      onRetry: onRetry,
      imageProviderBuilder: imageProviderBuilder,
      onSelected: (trainee) {
        Navigator.pop(ctx);
        onSelected(trainee);
      },
    ),
  );
}

class _CoachTraineePickerContent extends StatefulWidget {
  const _CoachTraineePickerContent({
    required this.title,
    required this.traineesListenable,
    required this.isLoadingListenable,
    required this.onRetry,
    required this.imageProviderBuilder,
    required this.onSelected,
  });

  final String title;
  final ValueListenable<List<TraineeModel>> traineesListenable;
  final ValueListenable<bool> isLoadingListenable;
  final Future<void> Function() onRetry;
  final ImageProvider? Function(String?) imageProviderBuilder;
  final ValueChanged<TraineeModel> onSelected;

  @override
  State<_CoachTraineePickerContent> createState() =>
      _CoachTraineePickerContentState();
}

class _CoachTraineePickerContentState
    extends State<_CoachTraineePickerContent> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: AppColors.black,
              ),
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                labelText: safeTr(
                  'coach.searchTraineePlaceholder',
                  fallback: 'ابحث بالاسم أو الهاتف أو البريد الإلكتروني...',
                  context: context,
                ),
                floatingLabelBehavior: FloatingLabelBehavior.auto,
                labelStyle: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.sp,
                  color: Colors.grey[600],
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.newPrimaryColor,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF4F6F8),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Expanded(
              child: ValueListenableBuilder<bool>(
                valueListenable: widget.isLoadingListenable,
                builder: (context, isLoading, _) {
                  return ValueListenableBuilder<List<TraineeModel>>(
                    valueListenable: widget.traineesListenable,
                    builder: (context, allTrainees, _) {
                      if (isLoading && allTrainees.isEmpty) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.newPrimaryColor,
                          ),
                        );
                      }

                      if (allTrainees.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.group_off_rounded,
                                size: 42.sp,
                                color: Colors.grey[400],
                              ),
                              SizedBox(height: 8.h),
                              Text(
                                safeTr(
                                  'coach.noTraineesLoaded',
                                  fallback: 'تعذر تحميل قائمة المتدربين حالياً',
                                  context: context,
                                ),
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  color: Colors.grey[600],
                                ),
                              ),
                              SizedBox(height: 10.h),
                              ElevatedButton.icon(
                                onPressed: widget.onRetry,
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: Text(
                                  safeTr(
                                    'common.retry',
                                    fallback: 'إعادة المحاولة',
                                    context: context,
                                  ),
                                  style: const TextStyle(fontFamily: 'Cairo'),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.newPrimaryColor,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final filtered = allTrainees.where((t) {
                        return SmartSearchHelper.matchesAnyField(_searchQuery, [
                          t.userName,
                          t.name,
                          t.email,
                          t.phone,
                          t.phoneNumber,
                        ]);
                      }).toList();

                      if (filtered.isEmpty) {
                        return Center(
                          child: Text(
                            safeTr(
                              'coach.noTraineeSearchMatch',
                              fallback: 'لا يوجد متدرب مطابق للبحث',
                              context: context,
                            ),
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.grey[600],
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => SizedBox(height: 8.h),
                        itemBuilder: (context, idx) {
                          final t = filtered[idx];
                          final imageProvider =
                              widget.imageProviderBuilder(t.image);
                          final displayName =
                              (t.userName != null && t.userName!.trim().isNotEmpty)
                                  ? t.userName!.trim()
                                  : (t.name ?? 'متدرب');
                          final subText = t.email ??
                              t.phone ??
                              t.phoneNumber ??
                              'مسجل في التطبيق';

                          return InkWell(
                            onTap: () => widget.onSelected(t),
                            borderRadius: BorderRadius.circular(12.r),
                            child: Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                  color: Colors.grey.withValues(alpha: 0.15),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20.r,
                                    backgroundColor: AppColors.newPrimaryColor
                                        .withValues(alpha: 0.1),
                                    backgroundImage: imageProvider,
                                    onBackgroundImageError: imageProvider != null
                                        ? (_, __) {}
                                        : null,
                                    child: imageProvider == null
                                        ? Icon(
                                            Icons.person,
                                            color: AppColors.newPrimaryColor,
                                            size: 20.sp,
                                          )
                                        : null,
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayName,
                                          style: TextStyle(
                                            fontFamily: 'Cairo',
                                            fontSize: 13.5.sp,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.black,
                                          ),
                                        ),
                                        Text(
                                          subText,
                                          style: TextStyle(
                                            fontFamily: 'Cairo',
                                            fontSize: 11.sp,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 14,
                                    color: Colors.grey,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
