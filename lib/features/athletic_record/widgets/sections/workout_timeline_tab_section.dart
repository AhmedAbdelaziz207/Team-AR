import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/core/utils/smart_search_helper.dart';
import 'package:team_ar/core/widgets/custom_text_form_field.dart';
import 'package:team_ar/features/athletic_record/models/athletic_record_summary.dart';
import 'package:team_ar/features/athletic_record/models/daily_workout_session.dart';
import 'package:team_ar/features/athletic_record/widgets/cards/daily_workout_session_card.dart';

enum _HistoryFilter { all, last7Days, last30Days, prOnly }

/// Trainee-first workout history view grouping logs into daily session cards
/// with quick timeframe/PR filtering and instant exercise search.
class WorkoutTimelineTabSection extends StatefulWidget {
  final AthleticRecordSummary summary;
  final bool isCoachView;
  final VoidCallback? onQuickCheckinTap;

  const WorkoutTimelineTabSection({
    super.key,
    required this.summary,
    this.isCoachView = false,
    this.onQuickCheckinTap,
  });

  @override
  State<WorkoutTimelineTabSection> createState() =>
      _WorkoutTimelineTabSectionState();
}

class _WorkoutTimelineTabSectionState extends State<WorkoutTimelineTabSection> {
  final TextEditingController _searchCtrl = TextEditingController();
  _HistoryFilter _activeFilter = _HistoryFilter.all;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<DailyWorkoutSession> _filteredSessions(
    List<DailyWorkoutSession> allSessions,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalizedQuery = SmartSearchHelper.normalize(_searchQuery);

    return allSessions.where((session) {
      if (_activeFilter == _HistoryFilter.last7Days &&
          today.difference(session.date).inDays > 7) {
        return false;
      }
      if (_activeFilter == _HistoryFilter.last30Days &&
          today.difference(session.date).inDays > 30) {
        return false;
      }
      if (_activeFilter == _HistoryFilter.prOnly && session.prCount == 0) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final matchesExercise = session.exercises.any(
          (e) => SmartSearchHelper.matchesAnyField(_searchQuery, [
            e.exerciseName,
          ]),
        );
        if (!matchesExercise) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final allSessions = DailyWorkoutSessionGrouper.groupByDay(
      timeline: summary.timeline,
      personalRecords: summary.personalRecords,
      checkins: summary.checkins,
    );

    if (allSessions.isEmpty) {
      return _EmptyHistoryView(
        isCoachView: widget.isCoachView,
        onQuickCheckinTap: widget.onQuickCheckinTap,
      );
    }

    final visibleSessions = _filteredSessions(allSessions);
    final kgUnit = safeTr('common.kgUnit', fallback: 'كجم', context: context);
    final tonUnit = safeTr('common.tonUnit', fallback: 'طن', context: context);
    final monthlyVolText = summary.monthlyVolumeKg >= 1000
        ? '${(summary.monthlyVolumeKg / 1000).toStringAsFixed(1)} $tonUnit'
        : '${summary.monthlyVolumeKg.toStringAsFixed(0)} $kgUnit';

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 96.h),
      children: [
        // 1. Compact Training History Hero Strip
        Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF102E50), Color(0xFF1E3A5F)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF102E50).withValues(alpha: 0.18),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _QuickHistoryStat(
                  value: '${allSessions.length}',
                  label: safeTr(
                    'record.historyDaysCount',
                    fallback: 'أيام التمرين',
                    context: context,
                  ),
                ),
              ),
              _VerticalHairline(),
              Expanded(
                child: _QuickHistoryStat(
                  value: '${summary.currentStreakDays} 🔥',
                  label: safeTr(
                    'record.streakCardTitle',
                    fallback: 'سلسلة الالتزام',
                    context: context,
                  ),
                ),
              ),
              _VerticalHairline(),
              Expanded(
                child: _QuickHistoryStat(
                  value: monthlyVolText,
                  label: safeTr(
                    'record.monthlyVolumeTitle',
                    fallback: 'الحمل الشهري',
                    context: context,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // 2. Instant Exercise Search (with Floating Label)
        CustomTextFormField(
          controller: _searchCtrl,
          hintText: safeTr(
            'record.searchExerciseHint',
            fallback: 'ابحث باسم التمرين داخل سجلك الرياضي...',
            context: context,
          ),
          prefixIcon: Icons.search_rounded,
          suffixIcon: _searchQuery.isNotEmpty ? Icons.close_rounded : null,
          onSuffixTap: _searchQuery.isNotEmpty
              ? () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
                }
              : null,
          onChanged: (val) => setState(() => _searchQuery = val),
          validator: (_) => null,
        ),
        SizedBox(height: 10.h),

        // 3. Timeframe & PR Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChipItem(
                label: safeTr('record.filterAll',
                    fallback: 'الكل', context: context),
                selected: _activeFilter == _HistoryFilter.all,
                onTap: () => setState(() => _activeFilter = _HistoryFilter.all),
              ),
              SizedBox(width: 6.w),
              _FilterChipItem(
                label: safeTr('record.filter7d',
                    fallback: 'آخر 7 أيام', context: context),
                selected: _activeFilter == _HistoryFilter.last7Days,
                onTap: () =>
                    setState(() => _activeFilter = _HistoryFilter.last7Days),
              ),
              SizedBox(width: 6.w),
              _FilterChipItem(
                label: safeTr('record.filter30d',
                    fallback: 'آخر 30 يوماً', context: context),
                selected: _activeFilter == _HistoryFilter.last30Days,
                onTap: () =>
                    setState(() => _activeFilter = _HistoryFilter.last30Days),
              ),
              SizedBox(width: 6.w),
              _FilterChipItem(
                label: safeTr('record.filterPrs',
                    fallback: 'أيام الأرقام القياسية 🏆', context: context),
                selected: _activeFilter == _HistoryFilter.prOnly,
                onTap: () =>
                    setState(() => _activeFilter = _HistoryFilter.prOnly),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // 4. Daily Workout Cards or Filter Empty State
        if (visibleSessions.isEmpty)
          Container(
            padding: EdgeInsets.all(22.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Icon(Icons.filter_list_off_rounded,
                    size: 40.sp, color: Colors.grey[400]),
                SizedBox(height: 8.h),
                Text(
                  safeTr(
                    'record.noFilterMatchHistory',
                    fallback: 'لا توجد جلسات تمرين مطابقة لهذا الفلتر أو البحث',
                    context: context,
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          )
        else
          ...visibleSessions.map(
            (session) => Padding(
              padding: EdgeInsets.only(bottom: 12.h),
              child: DailyWorkoutSessionCard(session: session),
            ),
          ),
      ],
    );
  }
}

class _QuickHistoryStat extends StatelessWidget {
  final String value;
  final String label;

  const _QuickHistoryStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.sp,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 10.sp,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}

class _VerticalHairline extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28.h,
      color: Colors.white.withValues(alpha: 0.16),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11.5.sp,
          fontWeight: FontWeight.bold,
          color: selected ? Colors.white : const Color(0xFF334155),
        ),
      ),
      selected: selected,
      selectedColor: const Color(0xFF102E50),
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? const Color(0xFF102E50) : const Color(0xFFCBD5E1),
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _EmptyHistoryView extends StatelessWidget {
  final bool isCoachView;
  final VoidCallback? onQuickCheckinTap;

  const _EmptyHistoryView({
    required this.isCoachView,
    this.onQuickCheckinTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 36.h, 16.w, 90.h),
      children: [
        Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18.r),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.all(14.r),
                decoration: BoxDecoration(
                  color: AppColors.newPrimaryColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.history_rounded,
                  size: 46.sp,
                  color: AppColors.newPrimaryColor,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                safeTr(
                  'record.noTimelineTitle',
                  fallback: 'لا توجد جلسات تمرين مسجّلة حتى الآن',
                  context: context,
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                safeTr(
                  'record.noTimelineSub',
                  fallback:
                      'عند تسجيل مجموعات وأوزان التمارين ستظهر هنا كل التفاصيل والتواريخ تلقائياً.',
                  context: context,
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              if (!isCoachView && onQuickCheckinTap != null) ...[
                SizedBox(height: 16.h),
                ElevatedButton.icon(
                  onPressed: onQuickCheckinTap,
                  icon: const Icon(Icons.add_chart_rounded),
                  label: Text(
                    safeTr(
                      'record.fabLogToday',
                      fallback: 'تسجيل اليوم',
                      context: context,
                    ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF102E50),
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 11.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
