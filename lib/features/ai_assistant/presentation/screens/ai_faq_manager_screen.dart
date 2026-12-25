import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/widgets/app_bar_back_button.dart';
import 'package:team_ar/features/ai_assistant/presentation/cubits/ai_faq_cubit.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/dialogs/ai_faq_editor_dialog.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_status_states.dart';

/// Feature 5: Coach-only management screen for approved FAQ answers.
class AiFaqManagerScreen extends StatefulWidget {
  final String coachId;
  const AiFaqManagerScreen({super.key, required this.coachId});

  @override
  State<AiFaqManagerScreen> createState() => _AiFaqManagerScreenState();
}

class _AiFaqManagerScreenState extends State<AiFaqManagerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AiFaqCubit>().load(coachId: widget.coachId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: const AppBarBackButton(),
        title: Text(
          'مكتبة الأسئلة المعتمدة',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: AppColors.black,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.newPrimaryColor,
        onPressed: () async {
          final draft = await showAiFaqEditorDialog(context);
          if (!context.mounted || draft == null) return;
          await context.read<AiFaqCubit>().saveFaq(
                coachId: widget.coachId,
                question: draft.question,
                answer: draft.answer,
              );
        },
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'سؤال جديد',
          style: TextStyle(fontFamily: 'Cairo', color: Colors.white),
        ),
      ),
      body: BlocBuilder<AiFaqCubit, AiFaqState>(
        builder: (context, state) {
          if (state.isLoading) {
            return Padding(
              padding: EdgeInsets.all(14.r),
              child: const AiLoadingSkeleton(rows: 4),
            );
          }
          if (state.errorMessage != null) {
            return Padding(
              padding: EdgeInsets.all(14.r),
              child: AiErrorRetryCard(
                message: state.errorMessage!,
                onRetry: () =>
                    context.read<AiFaqCubit>().load(coachId: widget.coachId),
              ),
            );
          }
          if (state.items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: AiEmptyCard(
                  icon: Icons.help_outline_rounded,
                  title: 'لا توجد إجابات معتمدة بعد',
                  subtitle: 'أضف إجاباتك ليستخدمها المساعد دون اختراع معلومات.',
                ),
              ),
            );
          }
          return ListView.separated(
            padding: EdgeInsets.all(12.r),
            itemCount: state.items.length,
            separatorBuilder: (_, __) => SizedBox(height: 8.h),
            itemBuilder: (ctx, i) {
              final faq = state.items[i];
              return Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
                child: ListTile(
                  title: Text(
                    faq.question,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    faq.answer,
                    style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'edit') {
                        final updated = await showAiFaqEditorDialog(
                          ctx,
                          existing: faq,
                        );
                        if (!ctx.mounted || updated == null) return;
                        await ctx.read<AiFaqCubit>().saveFaq(
                              id: faq.id,
                              coachId: widget.coachId,
                              question: updated.question,
                              answer: updated.answer,
                            );
                      } else if (value == 'delete') {
                        await ctx.read<AiFaqCubit>().removeFaq(
                              id: faq.id,
                              coachId: widget.coachId,
                            );
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('تعديل')),
                      PopupMenuItem(value: 'delete', child: Text('حذف')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
