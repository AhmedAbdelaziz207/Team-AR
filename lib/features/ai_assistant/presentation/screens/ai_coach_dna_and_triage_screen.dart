import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_fusion_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/cards/ai_evidence_badge_row.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';

/// 2-Tab Coach Powerhouse:
/// Tab 1: 60-Second Weekly Friday Triage Deck + Trainee Change Requests Inbox
/// Tab 2: Hybrid Coach DNA Vault (Manual Philosophy + Auto-Extracted Rules)
class AiCoachDnaAndTriageScreen extends StatefulWidget {
  final String coachId;
  final List<Map<String, String>> trainees;

  const AiCoachDnaAndTriageScreen({
    super.key,
    required this.coachId,
    this.trainees = const [],
  });

  @override
  State<AiCoachDnaAndTriageScreen> createState() =>
      _AiCoachDnaAndTriageScreenState();
}

class _AiCoachDnaAndTriageScreenState extends State<AiCoachDnaAndTriageScreen> {
  final TextEditingController _ruleCtrl = TextEditingController();
  String _category = 'training';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AiFusionCubit>().loadAll(
            coachId: widget.coachId,
            trainees: widget.trainees,
          );
    });
  }

  @override
  void dispose() {
    _ruleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: const AppBarBackButton(),
          title: Text(
            'مراجعة الجمعة وبصمة الكابتن',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15.5.sp,
              fontWeight: FontWeight.bold,
              color: AppColors.black,
            ),
          ),
          bottom: TabBar(
            labelColor: AppColors.newPrimaryColor,
            labelStyle: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
            ),
            tabs: const [
              Tab(text: 'مراجعة الـ 60 ثانية والطلبات'),
              Tab(text: 'بصمة الكابتن (Coach DNA)'),
            ],
          ),
        ),
        body: BlocBuilder<AiFusionCubit, AiFusionState>(
          builder: (context, state) {
            if (state.isLoading) {
              return Padding(
                padding: EdgeInsets.all(14.r),
                child: const AiLoadingSkeleton(rows: 4),
              );
            }
            return TabBarView(
              children: [
                _buildTriageTab(context, state),
                _buildDnaTab(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTriageTab(BuildContext context, AiFusionState state) {
    if (state.triageCards.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: AiEmptyCard(
            icon: Icons.fact_check_outlined,
            title: 'لا توجد بطاقات مراجعة حالياً',
            subtitle: 'افتح الشاشة من الرئيسية لعرض متدربيك وطلباتهم.',
          ),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.all(12.r),
      itemCount: state.triageCards.length,
      separatorBuilder: (_, __) => SizedBox(height: 10.h),
      itemBuilder: (ctx, i) {
        final card = state.triageCards[i];
        return Container(
          padding: EdgeInsets.all(14.r),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      card.traineeName,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    'التزام ${card.adherencePct}%',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F766E),
                    ),
                  ),
                ],
              ),
              if (card.evidence != null) ...[
                SizedBox(height: 6.h),
                AiEvidenceBadgeRow(evidence: card.evidence!),
              ],
              if (card.scannedMeals7d > 0 || card.offPlanMeals7d > 0) ...[
                SizedBox(height: 6.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: card.offPlanMeals7d > 0
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    'وجبات مصوّرة (7 أيام): ${card.scannedMeals7d} · خارج الخطة: ${card.offPlanMeals7d}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5.sp,
                      fontWeight: FontWeight.w600,
                      color: card.offPlanMeals7d > 0
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
              if (card.pendingRequests.isNotEmpty) ...[
                SizedBox(height: 8.h),
                ...card.pendingRequests.map(
                  (req) => Container(
                    margin: EdgeInsets.only(bottom: 6.h),
                    padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'طلب: ${req.title}',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'موافقة',
                          icon: const Icon(Icons.check_circle, color: Colors.green),
                          onPressed: state.isMutating
                              ? null
                              : () => ctx.read<AiFusionCubit>().resolveRequest(
                                    coachId: widget.coachId,
                                    requestId: req.id,
                                    approved: true,
                                    trainees: widget.trainees,
                                  ),
                        ),
                        IconButton(
                          tooltip: 'رفض',
                          icon: const Icon(Icons.cancel, color: Colors.red),
                          onPressed: state.isMutating
                              ? null
                              : () => ctx.read<AiFusionCubit>().resolveRequest(
                                    coachId: widget.coachId,
                                    requestId: req.id,
                                    approved: false,
                                    trainees: widget.trainees,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.all(10.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        card.draftCoachMessage,
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
                      ),
                    ),
                    IconButton(
                      tooltip: 'نسخ المسودة للشات',
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: card.draftCoachMessage),
                        );
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'تم نسخ مسودة الرسالة — راجعها وأرسلها بنفسك.',
                              style: TextStyle(fontFamily: 'Cairo'),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDnaTab(BuildContext context, AiFusionState state) {
    return ListView(
      padding: EdgeInsets.all(12.r),
      children: [
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'تصنيف القاعدة'),
          items: const [
            DropdownMenuItem(value: 'training', child: Text('فلسفة التدريب')),
            DropdownMenuItem(value: 'nutrition', child: Text('فلسفة التغذية')),
            DropdownMenuItem(value: 'communication', child: Text('أسلوب الرد')),
          ],
          onChanged: (v) => setState(() => _category = v ?? 'training'),
        ),
        SizedBox(height: 8.h),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ruleCtrl,
                decoration: InputDecoration(
                  hintText: 'مثال: لا أصف البار للمبتدئين في أول شهر...',
                  hintStyle: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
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
              onPressed: state.isMutating
                  ? null
                  : () {
                      final text = _ruleCtrl.text.trim();
                      if (text.length < 5) return;
                      _ruleCtrl.clear();
                      context.read<AiFusionCubit>().addManualRule(
                            coachId: widget.coachId,
                            category: _category,
                            text: text,
                          );
                    },
              child: const Text(
                'إضافة',
                style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        if (state.dnaRules.isEmpty)
          const AiEmptyCard(
            icon: Icons.psychology_outlined,
            title: 'أضف قواعد فلسفتك التدريبية',
            subtitle:
                'كما يقترح النظام قواعد تلقائياً عندما تعدّل ردود المساعد 3 مرات بنفس النمط.',
          )
        else
          ...state.dnaRules.map(
            (rule) => Card(
              color: rule.isAutoProposed ? const Color(0xFFFFFBEB) : Colors.white,
              margin: EdgeInsets.only(bottom: 8.h),
              child: ListTile(
                title: Text(
                  rule.ruleText,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  rule.isAutoProposed
                      ? 'مستنتجة تلقائياً من ${rule.evidenceCount} تعديلات لك — هل تعتمدها؟'
                      : 'قاعدة مفعّلة (${rule.category})',
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 10.5.sp),
                ),
                trailing: rule.isAutoProposed
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: state.isMutating
                                ? null
                                : () => context
                                    .read<AiFusionCubit>()
                                    .decideProposedRule(
                                      coachId: widget.coachId,
                                      ruleId: rule.id,
                                      approve: true,
                                    ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: state.isMutating
                                ? null
                                : () => context
                                    .read<AiFusionCubit>()
                                    .decideProposedRule(
                                      coachId: widget.coachId,
                                      ruleId: rule.id,
                                      approve: false,
                                    ),
                          ),
                        ],
                      )
                    : const Icon(Icons.verified_rounded, color: Color(0xFF0F766E)),
              ),
            ),
          ),
      ],
    );
  }
}
