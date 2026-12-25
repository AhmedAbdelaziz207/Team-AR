import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_plan_models.dart';

/// Features 13 & 17: Mandatory Before/After Preview -> Confirm -> Apply -> Undo card.
class AiPlanDiffCard extends StatelessWidget {
  final AiPlanDiffRevision revision;
  final bool isBusy;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final VoidCallback? onUndo;

  const AiPlanDiffCard({
    super.key,
    required this.revision,
    required this.isBusy,
    this.onConfirm,
    this.onCancel,
    this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final isApplied = revision.status == 'applied';
    final isUndone = revision.status == 'undone';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.compare_arrows_rounded, color: Color(0xFFB45309)),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  isApplied
                      ? 'تم تطبيق التعديل'
                      : isUndone
                          ? 'تم التراجع عن التعديل'
                          : 'معاينة التعديل (قبل التطبيق)',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(
            revision.summaryAr,
            style: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(
                child: _SnapshotBox(title: 'قبل', map: revision.before),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: _SnapshotBox(
                  title: 'بعد',
                  map: revision.after,
                  highlight: true,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          if (!isApplied && !isUndone)
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: isBusy ? null : onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.newPrimaryColor,
                    ),
                    child: isBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'تأكيد التطبيق',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                SizedBox(width: 8.w),
                OutlinedButton(
                  onPressed: isBusy ? null : onCancel,
                  child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
                ),
              ],
            )
          else if (isApplied && onUndo != null)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: isBusy ? null : onUndo,
                icon: const Icon(Icons.undo_rounded),
                label: const Text(
                  'تراجع واسترجاع السابق',
                  style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SnapshotBox extends StatelessWidget {
  final String title;
  final Map<String, Object?> map;
  final bool highlight;

  const _SnapshotBox({
    required this.title,
    required this.map,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final entries = map.entries.take(4).toList();
    return Container(
      padding: EdgeInsets.all(8.r),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFECFDF5) : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: highlight ? const Color(0xFF6EE7B7) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5.sp,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF334155),
            ),
          ),
          if (entries.isEmpty)
            Text(
              '—',
              style: TextStyle(fontFamily: 'Cairo', fontSize: 10.sp),
            )
          else
            ...entries.map(
              (e) => Text(
                '${e.key}: ${e.value ?? ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Cairo', fontSize: 10.sp),
              ),
            ),
        ],
      ),
    );
  }
}
