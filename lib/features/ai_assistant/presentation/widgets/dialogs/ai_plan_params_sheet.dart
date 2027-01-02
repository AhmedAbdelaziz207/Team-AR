import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/features/ai_assistant/domain/entities/ai_copilot_models.dart';
import 'package:team_ar/features/ai_assistant/presentation/widgets/sections/ai_copilot_tokens.dart';

class AiPlanParamsInput {
  final String planType;
  final String goal;
  final double weightKg;
  final int daysPerWeek;
  final String level;
  final List<String> equipment;
  final List<String> restrictions;

  const AiPlanParamsInput({
    required this.planType,
    required this.goal,
    required this.weightKg,
    required this.daysPerWeek,
    required this.level,
    required this.equipment,
    required this.restrictions,
  });
}

Future<AiPlanParamsInput?> showAiPlanParamsSheet(
  BuildContext context, {
  required String planType,
  AiTraineeProfileSummary? trainee,
}) {
  return showModalBottomSheet<AiPlanParamsInput>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AiPlanParamsSheet(planType: planType, trainee: trainee),
  );
}

class _AiPlanParamsSheet extends StatefulWidget {
  final String planType;
  final AiTraineeProfileSummary? trainee;

  const _AiPlanParamsSheet({required this.planType, this.trainee});

  @override
  State<_AiPlanParamsSheet> createState() => _AiPlanParamsSheetState();
}

class _AiPlanParamsSheetState extends State<_AiPlanParamsSheet> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _restrictionsCtrl;
  late String _goal;
  late int _days;
  String _level = 'intermediate';
  final Set<String> _equipment = {'dumbbell', 'bodyweight', 'machine', 'barbell'};

  static const _equipLabels = {
    'bodyweight': 'وزن الجسم',
    'dumbbell': 'دمبل',
    'barbell': 'بار',
    'machine': 'أجهزة جيم',
    'band': 'حبل مقاومة',
  };

  @override
  void initState() {
    super.initState();
    final t = widget.trainee;
    _weightCtrl = TextEditingController(
      text: (t?.weightKg ?? 0) > 0 ? t!.weightKg!.round().toString() : '',
    );
    _restrictionsCtrl = TextEditingController(text: t?.allergies ?? '');
    final g = (t?.goal ?? '').trim();
    if (g.contains('تضخيم') || g.contains('زياد')) {
      _goal = 'تضخيم';
    } else if (g.contains('لياق') || g.contains('ثبات')) {
      _goal = 'لياقة';
    } else {
      _goal = 'تخسيس';
    }
    final td = t?.trainingDays ?? 4;
    _days = td.clamp(3, 5);
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _restrictionsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNutrition = widget.planType == 'nutrition';
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 18.h + bottomInset),
      decoration: BoxDecoration(
        color: AiCopilotTokens.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: AiCopilotTokens.border,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              isNutrition
                  ? 'معطيات خطة التغذية${widget.trainee != null ? ' — ${widget.trainee!.name}' : ''}'
                  : 'معطيات خطة التمرين${widget.trainee != null ? ' — ${widget.trainee!.name}' : ''}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
                color: AiCopilotTokens.inkPrimary,
              ),
            ),
            if (widget.trainee != null)
              Padding(
                padding: EdgeInsets.only(top: 2.h),
                child: Text(
                  'مُعبّأة تلقائياً من ملف المتدرب الحقيقي — عدّل فقط ما تريد تغييره.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.sp,
                    color: AiCopilotTokens.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _goal,
                    decoration: const InputDecoration(
                      labelText: 'الهدف',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'تخسيس', child: Text('تخسيس / تنشيف')),
                      DropdownMenuItem(value: 'تضخيم', child: Text('تضخيم / زيادة عضل')),
                      DropdownMenuItem(value: 'لياقة', child: Text('لياقة / ثبات')),
                    ],
                    onChanged: (v) => setState(() => _goal = v ?? 'تخسيس'),
                  ),
                ),
                SizedBox(width: 10.w),
                SizedBox(
                  width: 110.w,
                  child: TextField(
                    controller: _weightCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الوزن (كجم)',
                      hintText: 'مثال: 82',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            if (isNutrition)
              TextField(
                controller: _restrictionsCtrl,
                decoration: const InputDecoration(
                  labelText: 'حساسيات أو أطعمة ممنوعة (اختياري)',
                  hintText: 'مثال: ألبان، فول سوداني، نباتي',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _days,
                      decoration: const InputDecoration(
                        labelText: 'الأيام / أسبوع',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 3, child: Text('3 أيام')),
                        DropdownMenuItem(value: 4, child: Text('4 أيام')),
                        DropdownMenuItem(value: 5, child: Text('5 أيام')),
                      ],
                      onChanged: (v) => setState(() => _days = v ?? 4),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _level,
                      decoration: const InputDecoration(
                        labelText: 'المستوى',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'beginner', child: Text('مبتدئ')),
                        DropdownMenuItem(
                          value: 'intermediate',
                          child: Text('متوسط'),
                        ),
                        DropdownMenuItem(value: 'advanced', child: Text('متقدم')),
                      ],
                      onChanged: (v) =>
                          setState(() => _level = v ?? 'intermediate'),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Text(
                'الأدوات المتاحة',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: AiCopilotTokens.inkSecondary,
                ),
              ),
              SizedBox(height: 6.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 6.h,
                children: _equipLabels.entries.map((e) {
                  final active = _equipment.contains(e.key);
                  return FilterChip(
                    label: Text(
                      e.value,
                      style: TextStyle(fontFamily: 'Cairo', fontSize: 11.sp),
                    ),
                    selected: active,
                    selectedColor: AiCopilotTokens.primarySoft,
                    checkmarkColor: AiCopilotTokens.primary,
                    onSelected: (v) => setState(() {
                      if (v) {
                        _equipment.add(e.key);
                      } else if (_equipment.length > 1) {
                        _equipment.remove(e.key);
                      }
                    }),
                  );
                }).toList(),
              ),
            ],
            SizedBox(height: 16.h),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AiCopilotTokens.primary,
                padding: EdgeInsets.symmetric(vertical: 12.h),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(AiCopilotTokens.controlRadius),
                ),
              ),
              onPressed: () {
                final w = double.tryParse(_weightCtrl.text.trim()) ?? 0;
                if (isNutrition && (w < 35 || w > 220)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'اكتب وزناً حقيقياً بين 35 و220 كجم.',
                        style: TextStyle(fontFamily: 'Cairo'),
                      ),
                    ),
                  );
                  return;
                }
                final restr = _restrictionsCtrl.text
                    .split(RegExp(r'[,،/\n]+'))
                    .map((s) => s.trim())
                    .where((s) => s.length >= 2)
                    .toList();
                Navigator.pop(
                  context,
                  AiPlanParamsInput(
                    planType: widget.planType,
                    goal: _goal,
                    weightKg: w > 0 ? w : 75,
                    daysPerWeek: _days,
                    level: _level,
                    equipment: _equipment.toList(),
                    restrictions: restr,
                  ),
                );
              },
              child: Text(
                isNutrition ? 'توليد مسودة التغذية' : 'توليد مسودة التمرين',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
