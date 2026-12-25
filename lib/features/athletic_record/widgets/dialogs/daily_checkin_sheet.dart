import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/theme/app_colors.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/athletic_record/models/body_checkin_model.dart';
import 'package:team_ar/features/athletic_record/services/athletic_analytics_engine.dart';

/// Shows a modal bottom sheet for logging daily weight, recovery, measurements, and pain flags.
Future<void> showDailyCheckinSheet({
  required BuildContext context,
  required String traineeId,
  double? initialWeightKg,
  required Future<bool> Function(BodyCheckinModel checkin) onSubmit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
    ),
    builder: (_) => _DailyCheckinSheetContent(
      traineeId: traineeId,
      initialWeightKg: initialWeightKg,
      onSubmit: onSubmit,
    ),
  );
}

class _DailyCheckinSheetContent extends StatefulWidget {
  final String traineeId;
  final double? initialWeightKg;
  final Future<bool> Function(BodyCheckinModel checkin) onSubmit;

  const _DailyCheckinSheetContent({
    required this.traineeId,
    this.initialWeightKg,
    required this.onSubmit,
  });

  @override
  State<_DailyCheckinSheetContent> createState() =>
      _DailyCheckinSheetContentState();
}

class _DailyCheckinSheetContentState extends State<_DailyCheckinSheetContent> {
  late final TextEditingController _weightCtrl;
  final TextEditingController _stepsCtrl = TextEditingController();
  final TextEditingController _bodyFatCtrl = TextEditingController();
  final TextEditingController _waistCtrl = TextEditingController();
  final TextEditingController _chestCtrl = TextEditingController();
  final TextEditingController _armCtrl = TextEditingController();
  final TextEditingController _thighCtrl = TextEditingController();
  final TextEditingController _painCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  double _waterLiters = 2.5;
  double _sleepHours = 7.5;
  int _energyLevel = 4;
  bool _painFlag = false;
  bool _showMeasurements = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: widget.initialWeightKg != null && widget.initialWeightKg! > 0
          ? widget.initialWeightKg!.toStringAsFixed(1)
          : '',
    );
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _stepsCtrl.dispose();
    _bodyFatCtrl.dispose();
    _waistCtrl.dispose();
    _chestCtrl.dispose();
    _armCtrl.dispose();
    _thighCtrl.dispose();
    _painCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double? _parseDouble(TextEditingController ctrl) {
    final text = ctrl.text.trim().replaceAll(',', '.');
    return text.isEmpty ? null : double.tryParse(text);
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final now = DateTime.now();
    final checkin = BodyCheckinModel(
      id: 'local_chk_${now.microsecondsSinceEpoch}',
      traineeId: widget.traineeId,
      recordedAt: now,
      dateKey: AthleticAnalyticsEngine.dateKey(now),
      weightKg: _parseDouble(_weightCtrl),
      bodyFatPct: _parseDouble(_bodyFatCtrl),
      waistCm: _parseDouble(_waistCtrl),
      chestCm: _parseDouble(_chestCtrl),
      armCm: _parseDouble(_armCtrl),
      thighCm: _parseDouble(_thighCtrl),
      waterLiters: _waterLiters,
      sleepHours: _sleepHours,
      steps: int.tryParse(_stepsCtrl.text.trim()),
      energyLevel: _energyLevel,
      painFlag: _painFlag,
      painNote: _painFlag ? _painCtrl.text.trim() : null,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      isSynced: false,
    );

    final ok = await widget.onSubmit(checkin);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              safeTr(
                'record.checkinSheetTitle',
                fallback: 'تسجيل قياسات اليوم وحالة الاستشفاء',
                context: context,
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15.5.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F172A),
              ),
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: _numField(
                    _weightCtrl,
                    safeTr('record.weightFieldLabel',
                        fallback: 'الوزن (كجم)', context: context),
                    Icons.monitor_weight_outlined,
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: _numField(
                    _stepsCtrl,
                    safeTr('record.stepsFieldLabel',
                        fallback: 'الخطوات اليومية', context: context),
                    Icons.directions_walk_rounded,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            _StepperRow(
              label: safeTr('record.waterFieldLabel',
                  fallback: '💧 شرب المياه (لتر)', context: context),
              valueText: _waterLiters.toStringAsFixed(1),
              onMinus: () => setState(
                  () => _waterLiters = (_waterLiters - 0.5).clamp(0.0, 10.0)),
              onPlus: () => setState(
                  () => _waterLiters = (_waterLiters + 0.5).clamp(0.0, 10.0)),
            ),
            SizedBox(height: 8.h),
            _StepperRow(
              label: safeTr('record.sleepFieldLabel',
                  fallback: '😴 ساعات النوم', context: context),
              valueText: _sleepHours.toStringAsFixed(1),
              onMinus: () => setState(
                  () => _sleepHours = (_sleepHours - 0.5).clamp(2.0, 14.0)),
              onPlus: () => setState(
                  () => _sleepHours = (_sleepHours + 0.5).clamp(2.0, 14.0)),
            ),
            SizedBox(height: 10.h),
            Text(
              safeTr(
                'record.energyLevelLabel',
                fallback: '⚡ مستوى الطاقة اليوم ($_energyLevel / 5)',
                args: ['$_energyLevel'],
                context: context,
              ),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF334155),
              ),
            ),
            SizedBox(height: 6.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(5, (i) {
                final lvl = i + 1;
                final selected = _energyLevel == lvl;
                return ChoiceChip(
                  label: Text('$lvl'),
                  selected: selected,
                  selectedColor: AppColors.newPrimaryColor,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: selected ? Colors.white : const Color(0xFF334155),
                  ),
                  onSelected: (_) => setState(() => _energyLevel = lvl),
                );
              }),
            ),
            SizedBox(height: 8.h),
            InkWell(
              onTap: () => setState(() => _showMeasurements = !_showMeasurements),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 6.h),
                child: Row(
                  children: [
                    Icon(
                      _showMeasurements ? Icons.expand_less : Icons.expand_more,
                      color: const Color(0xFF102E50),
                    ),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(
                        safeTr(
                          'record.optionalMeasurementsTitle',
                          fallback: 'إضافة مقاسات الجسم ونسبة الدهون (اختياري)',
                          context: context,
                        ),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF102E50),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showMeasurements) ...[
              Row(
                children: [
                  Expanded(
                    child: _numField(
                      _bodyFatCtrl,
                      safeTr('record.bodyFatField',
                          fallback: 'الدهون %', context: context),
                      Icons.percent_rounded,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _numField(
                      _waistCtrl,
                      safeTr('record.waistField',
                          fallback: 'الوسط (سم)', context: context),
                      Icons.straighten_rounded,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(
                    child: _numField(
                      _chestCtrl,
                      safeTr('record.chestField',
                          fallback: 'الصدر (سم)', context: context),
                      Icons.straighten_rounded,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _numField(
                      _armCtrl,
                      safeTr('record.armField',
                          fallback: 'الذراع (سم)', context: context),
                      Icons.straighten_rounded,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _numField(
                      _thighCtrl,
                      safeTr('record.thighField',
                          fallback: 'الفخذ (سم)', context: context),
                      Icons.straighten_rounded,
                    ),
                  ),
                ],
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: Colors.redAccent,
              title: Text(
                safeTr(
                  'record.painQuestion',
                  fallback: 'هل تشعر بألم أو إجهاد مفصل غير طبيعي؟',
                  context: context,
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              value: _painFlag,
              onChanged: (v) => setState(() => _painFlag = v),
            ),
            if (_painFlag) ...[
              TextField(
                controller: _painCtrl,
                decoration: InputDecoration(
                  labelText: safeTr(
                    'record.painHint',
                    fallback:
                        'اكتب مكان الألم أو التفاصيل ليراها المدرب فوراً...',
                    context: context,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.auto,
                  alignLabelWithHint: true,
                  labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r)),
                ),
              ),
              SizedBox(height: 8.h),
            ],
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: safeTr(
                  'record.dailyNotesHint',
                  fallback: 'ملاحظات إضافية عن يومك (اختياري)',
                  context: context,
                ),
                floatingLabelBehavior: FloatingLabelBehavior.auto,
                alignLabelWithHint: true,
                labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 12.sp),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r)),
              ),
            ),
            SizedBox(height: 14.h),
            SizedBox(
              height: 48.h,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: Text(
                  _isSubmitting
                      ? safeTr('common.saving',
                          fallback: 'جاري الحفظ...', context: context)
                      : safeTr('record.saveToRecordBtn',
                          fallback: 'حفظ في السجل الرياضي', context: context),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.newPrimaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numField(TextEditingController ctrl, String label, IconData icon) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 11.5.sp),
        prefixIcon: Icon(icon, size: 17),
        prefixIconConstraints: BoxConstraints(minWidth: 34.w, minHeight: 34.h),
        contentPadding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  final String label;
  final String valueText;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _StepperRow({
    required this.label,
    required this.valueText,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(onPressed: onMinus, icon: const Icon(Icons.remove_circle_outline)),
          Text(
            valueText,
            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
          ),
          IconButton(onPressed: onPlus, icon: const Icon(Icons.add_circle_outline)),
        ],
      ),
    );
  }
}
