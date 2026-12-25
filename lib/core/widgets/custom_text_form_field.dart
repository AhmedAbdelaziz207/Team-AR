import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:team_ar/core/utils/app_local_keys.dart';
import '../theme/app_colors.dart';

class CustomTextFormField extends StatefulWidget {
  const CustomTextFormField({
    super.key,
    this.formKey,
    this.readOnly,
    this.validator,
    this.hintText,
    this.labelText,
    this.useFloatingLabel = true,
    this.focusNode,
    this.suffixIcon,
    this.prefixIcon,
    this.obscureText,
    this.textDirection,
    this.controller,
    this.isMultiline = false,
    this.keyboardType,
    this.onFieldSubmitted,
    this.iconColor,
    this.onChanged,
    this.onSaved,
    this.onSuffixTap,
    this.isAdmin = false,
  });

  final GlobalKey<FormState>? formKey;
  final String? Function(String?)? validator;
  final String? hintText;
  final String? labelText;
  final bool useFloatingLabel;
  final FocusNode? focusNode;
  final IconData? suffixIcon;
  final VoidCallback? onSuffixTap;
  final IconData? prefixIcon;
  final bool? obscureText;
  final TextDirection? textDirection;
  final TextEditingController? controller;
  final bool isMultiline;
  final TextInputType? keyboardType;
  final Function(String)? onFieldSubmitted;
  final Function(String)? onChanged;
  final void Function(String?)? onSaved;
  final Color? iconColor;
  final bool? isAdmin;
  final bool? readOnly;

  @override
  State<CustomTextFormField> createState() => _CustomTextFormFieldState();
}

class _CustomTextFormFieldState extends State<CustomTextFormField> {
  bool _hasError = false;
  String? _errorText;
  bool _isFocused = false;
  bool _internalHasText = false;
  FocusNode? _ownedFocusNode;

  FocusNode get _effectiveFocusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocusNode = FocusNode();
    }
    _effectiveFocusNode.addListener(_handleFocusChange);
    widget.controller?.addListener(_handleControllerChange);
    _internalHasText = widget.controller?.text.isNotEmpty ?? false;
  }

  @override
  void didUpdateWidget(covariant CustomTextFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)?.removeListener(_handleFocusChange);
      if (widget.focusNode == null && _ownedFocusNode == null) {
        _ownedFocusNode = FocusNode();
      } else if (widget.focusNode != null && _ownedFocusNode != null) {
        _ownedFocusNode!.dispose();
        _ownedFocusNode = null;
      }
      _effectiveFocusNode.addListener(_handleFocusChange);
      _isFocused = _effectiveFocusNode.hasFocus;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_handleControllerChange);
      widget.controller?.addListener(_handleControllerChange);
      _internalHasText = widget.controller?.text.isNotEmpty ?? _internalHasText;
    }
  }

  void _handleFocusChange() {
    final focused = _effectiveFocusNode.hasFocus;
    if (focused != _isFocused && mounted) {
      setState(() => _isFocused = focused);
    }
  }

  void _handleControllerChange() {
    final hasText = widget.controller?.text.isNotEmpty ?? false;
    if (hasText != _internalHasText && mounted) {
      setState(() => _internalHasText = hasText);
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChange);
    _ownedFocusNode?.dispose();
    widget.controller?.removeListener(_handleControllerChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveLabel = (widget.labelText?.trim().isNotEmpty == true)
        ? widget.labelText!.trim()
        : (widget.hintText?.trim() ?? '');
    final bool hasText = widget.controller != null
        ? widget.controller!.text.isNotEmpty
        : _internalHasText;
    final bool isFloated = widget.useFloatingLabel &&
        effectiveLabel.isNotEmpty &&
        (_isFocused || hasText);
    final bool isAdminStyle = widget.isAdmin ?? false;
    final Color accentColor =
        isAdminStyle ? AppColors.primaryColor : AppColors.newPrimaryColor;
    final String? innerHint = isFloated
        ? ((widget.labelText != null &&
                widget.hintText != null &&
                widget.hintText!.trim() != widget.labelText!.trim())
            ? widget.hintText
            : null)
        : (effectiveLabel.isNotEmpty ? effectiveLabel : widget.hintText);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => SizeTransition(
            sizeFactor: anim,
            alignment: Alignment.topCenter,
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: isFloated
              ? Padding(
                  key: ValueKey('floating_label_$effectiveLabel'),
                  padding: EdgeInsets.only(bottom: 6.h, left: 4.w, right: 4.w),
                  child: Text(
                    effectiveLabel,
                    softWrap: true,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                      color: _hasError
                          ? AppColors.red
                          : (_isFocused
                              ? accentColor
                              : const Color(0xFF475569)),
                    ),
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('floating_label_empty')),
        ),
        Directionality(
          textDirection: widget.textDirection ?? Directionality.of(context),
          child: TextFormField(
            focusNode: _effectiveFocusNode,
            onFieldSubmitted: widget.onFieldSubmitted,
            readOnly: widget.readOnly ?? false,
            style: TextStyle(
              color: AppColors.black,
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              fontFamily: "Cairo",
            ),
            onChanged: (value) {
              final nextHasText = value.isNotEmpty;
              if (_hasError || nextHasText != _internalHasText) {
                setState(() {
                  _hasError = false;
                  _errorText = null;
                  _internalHasText = nextHasText;
                });
              }
              if (widget.onChanged != null) {
                widget.onChanged!(value);
              }
            },
            onSaved: widget.onSaved,
            keyboardType: widget.keyboardType,
            minLines: widget.isMultiline ? 2 : 1,
            maxLines: widget.isMultiline ? 4 : 1,
            controller: widget.controller,
            obscureText: widget.obscureText ?? false,
            validator: (value) {
              final validatorFn = widget.validator ??
                  (val) {
                    if (val == null || val.isEmpty) {
                      return AppLocalKeys.fieldRequired.tr();
                    }
                    return null;
                  };

              final result = validatorFn(value);
              setState(() {
                _hasError = result != null;
                _errorText = result;
              });
              return result;
            },
            textAlign: TextAlign.start,
            decoration: InputDecoration(
              hintText: innerHint,
              hintMaxLines: 3,
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13.sp,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: AppColors.black.withValues(alpha: 0.52),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 14.w,
                vertical: 14.h,
              ),
              prefixIconConstraints: BoxConstraints(
                minWidth: 40.w,
                minHeight: 40.h,
              ),
              suffixIconConstraints: BoxConstraints(
                minWidth: 40.w,
                minHeight: 40.h,
              ),
              prefixIcon: widget.prefixIcon != null
                  ? Icon(
                      widget.prefixIcon,
                      color: _hasError
                          ? AppColors.red
                          : (widget.iconColor ?? Colors.grey),
                    )
                  : null,
              suffixIcon: _hasError
                  ? const Icon(
                      Icons.error_outline,
                      color: AppColors.red,
                    )
                  : (widget.suffixIcon != null
                      ? GestureDetector(
                          onTap: widget.onSuffixTap,
                          child: Icon(
                            widget.suffixIcon,
                            color: widget.iconColor ?? Colors.grey,
                          ),
                        )
                      : null),
              filled: true,
              fillColor: _hasError
                  ? AppColors.red.withValues(alpha: 0.1)
                  : (isAdminStyle
                      ? AppColors.primaryColor.withValues(alpha: 0.055)
                      : AppColors.copperColor.withValues(alpha: 0.055)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: _hasError
                    ? const BorderSide(color: AppColors.red, width: 1.0)
                    : BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: _hasError
                    ? const BorderSide(color: AppColors.red, width: 1.0)
                    : BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: _hasError
                    ? const BorderSide(color: AppColors.red, width: 1.5)
                    : BorderSide(color: accentColor, width: 1.5),
              ),
            ),
          ),
        ),
        if (_hasError && _errorText != null)
          Padding(
            padding: EdgeInsets.only(top: 4.h, right: 12.w, left: 12.w),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  color: AppColors.red,
                  size: 14.sp,
                ),
                SizedBox(width: 4.w),
                Expanded(
                  child: Text(
                    _errorText!,
                    style: TextStyle(
                      color: AppColors.red,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
