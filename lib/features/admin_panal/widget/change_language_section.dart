import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/prefs/shared_pref_manager.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/app_constants.dart';
import '../../../core/utils/app_local_keys.dart';

class LanguageSelection extends StatefulWidget {
  const LanguageSelection({super.key});

  @override
  State<LanguageSelection> createState() => _LanguageSelectionState();
}

class _LanguageSelectionState extends State<LanguageSelection> {
  bool _isSwitching = false;

  @override
  void initState() {
    super.initState();
    _syncStoredPreferenceWithLocale();
  }

  Future<void> _syncStoredPreferenceWithLocale() async {
    final saved =
        await SharedPreferencesHelper.getString(AppConstants.language);
    if (!mounted) return;
    final activeCode = context.locale.languageCode;
    if (saved == null || saved.isEmpty) {
      await SharedPreferencesHelper.setData(AppConstants.language, activeCode);
    }
  }

  Future<void> _changeLanguage(String targetCode) async {
    if (_isSwitching || context.locale.languageCode == targetCode) return;
    setState(() => _isSwitching = true);
    try {
      await SharedPreferencesHelper.setData(AppConstants.language, targetCode);
      if (!mounted) return;
      await context.setLocale(Locale(targetCode));
    } finally {
      if (mounted) {
        setState(() => _isSwitching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentCode = context.locale.languageCode;
    final isArabicSelected = currentCode == AppConstants.languageArabicCode;
    final isEnglishSelected = currentCode == AppConstants.languageEnglishCode;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.language, size: 22.sp),
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    AppLocalKeys.language.tr(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildLanguageButton(
                label: AppLocalKeys.arabic.tr(),
                isSelected: isArabicSelected,
                onTap: _isSwitching
                    ? null
                    : () => _changeLanguage(AppConstants.languageArabicCode),
              ),
              SizedBox(width: 6.w),
              _buildLanguageButton(
                label: AppLocalKeys.english.tr(),
                isSelected: isEnglishSelected,
                onTap: _isSwitching
                    ? null
                    : () => _changeLanguage(AppConstants.languageEnglishCode),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageButton({
    required String label,
    required bool isSelected,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.newPrimaryColor : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5.sp,
            color: isSelected ? Colors.white : Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
