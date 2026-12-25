import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

/// Translates [key] via `easy_localization`, subscribing [context] when passed
/// so widgets rebuild immediately on locale switch, while safely falling back
/// to [fallback] in uninitialized unit-test environments or missing keys.
String safeTr(
  String key, {
  String? fallback,
  List<String>? args,
  Map<String, String>? namedArgs,
  BuildContext? context,
}) {
  try {
    final translated = tr(
      key,
      context: context,
      args: args,
      namedArgs: namedArgs,
    );
    if (translated.isNotEmpty && translated != key) {
      return translated;
    }
  } catch (_) {
    // EasyLocalization may be uninitialized inside pure unit tests.
  }
  return _formatFallback(fallback ?? key, args: args, namedArgs: namedArgs);
}

/// Returns `true` when the active locale is Arabic (or defaults to `true` in
/// headless unit tests where `EasyLocalization` is not mounted).
bool isArabicLocale([BuildContext? context]) {
  try {
    if (context != null) {
      return context.locale.languageCode == 'ar';
    }
    return Intl.getCurrentLocale().startsWith('ar');
  } catch (_) {
    return true;
  }
}

String _formatFallback(
  String template, {
  List<String>? args,
  Map<String, String>? namedArgs,
}) {
  var result = template;
  if (namedArgs != null) {
    namedArgs.forEach((k, v) {
      result = result.replaceAll('{$k}', v);
    });
  }
  if (args != null) {
    for (final arg in args) {
      result = result.replaceFirst('{}', arg);
    }
  }
  return result;
}
