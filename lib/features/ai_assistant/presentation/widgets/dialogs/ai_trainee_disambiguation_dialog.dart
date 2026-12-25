import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_models.dart';

/// Feature 16: Disambiguation dialog so two trainees sharing a name are NEVER merged.
Future<AiTraineeLookupMatch?> showAiTraineeDisambiguationDialog(
  BuildContext context, {
  required List<AiTraineeLookupMatch> matches,
}) {
  return showDialog<AiTraineeLookupMatch>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      title: Text(
        'اختار المتدرب المقصود',
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: matches.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, index) {
            final m = matches[index];
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(
                m.name,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'معرّف: ${m.id}',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 10.sp),
              ),
              onTap: () => Navigator.pop(ctx, m),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء', style: TextStyle(fontFamily: 'Cairo')),
        ),
      ],
    ),
  );
}
