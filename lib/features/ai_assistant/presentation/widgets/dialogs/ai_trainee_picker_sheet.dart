import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';

Future<AiTraineeProfileSummary?> showAiTraineePickerSheet(
  BuildContext context, {
  required List<AiTraineeProfileSummary> trainees,
  String? selectedTraineeId,
}) {
  return showModalBottomSheet<AiTraineeProfileSummary>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AiTraineePickerSheet(
      trainees: trainees,
      selectedTraineeId: selectedTraineeId,
    ),
  );
}

class _AiTraineePickerSheet extends StatefulWidget {
  final List<AiTraineeProfileSummary> trainees;
  final String? selectedTraineeId;

  const _AiTraineePickerSheet({
    required this.trainees,
    this.selectedTraineeId,
  });

  @override
  State<_AiTraineePickerSheet> createState() => _AiTraineePickerSheetState();
}

class _AiTraineePickerSheetState extends State<_AiTraineePickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.trainees
        : widget.trainees
            .where((t) =>
                t.name.toLowerCase().contains(q) ||
                (t.goal ?? '').toLowerCase().contains(q))
            .toList();

    return Container(
      constraints: BoxConstraints(maxHeight: 0.78.sh),
      padding: EdgeInsets.fromLTRB(
        16.w,
        12.h,
        16.w,
        16.h + MediaQuery.viewInsetsOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AiCopilotTokens.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38.w,
            height: 4.h,
            decoration: BoxDecoration(
              color: AiCopilotTokens.border,
              borderRadius: BorderRadius.circular(4.r),
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: Text(
                  'اختيار متدرب للتركيز (${widget.trainees.length})',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w800,
                    color: AiCopilotTokens.inkPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث بالاسم أو الهدف...',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                color: AiCopilotTokens.inkMuted,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AiCopilotTokens.inkMuted,
              ),
              filled: true,
              fillColor: AiCopilotTokens.canvas,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AiCopilotTokens.controlRadius),
                borderSide: const BorderSide(color: AiCopilotTokens.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AiCopilotTokens.controlRadius),
                borderSide: const BorderSide(color: AiCopilotTokens.border),
              ),
            ),
          ),
          SizedBox(height: 10.h),
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: 28.h),
                    child: Text(
                      widget.trainees.isEmpty
                          ? 'لا يوجد متدربون محمّلون حالياً.'
                          : 'لا يوجد متدرب مطابق لبحثك.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5.sp,
                        color: AiCopilotTokens.inkMuted,
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => SizedBox(height: 6.h),
                    itemBuilder: (_, i) {
                      final t = filtered[i];
                      final isSelected = t.id == widget.selectedTraineeId;
                      return Material(
                        color: isSelected
                            ? AiCopilotTokens.primarySoft
                            : AiCopilotTokens.canvas,
                        borderRadius: BorderRadius.circular(
                          AiCopilotTokens.controlRadius,
                        ),
                        child: ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AiCopilotTokens.controlRadius,
                            ),
                            side: BorderSide(
                              color: isSelected
                                  ? AiCopilotTokens.primaryBorder
                                  : AiCopilotTokens.border,
                            ),
                          ),
                          leading: CircleAvatar(
                            radius: 17.r,
                            backgroundColor: isSelected
                                ? AiCopilotTokens.primary
                                : AiCopilotTokens.surfaceSubtle,
                            child: Text(
                              t.name.characters.firstOrNull ?? 'م',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? Colors.white
                                    : AiCopilotTokens.inkPrimary,
                              ),
                            ),
                          ),
                          title: Text(
                            t.name,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: AiCopilotTokens.inkPrimary,
                            ),
                          ),
                          subtitle: Text(
                            t.shortMeta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 10.5.sp,
                              color: AiCopilotTokens.inkSecondary,
                            ),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AiCopilotTokens.primary,
                                )
                              : const Icon(
                                  Icons.chevron_left_rounded,
                                  color: AiCopilotTokens.inkMuted,
                                ),
                          onTap: () => Navigator.pop(context, t),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
