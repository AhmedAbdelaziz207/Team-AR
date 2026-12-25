/// Locale-tolerant Arabic & Latin search normalization and multi-token matching.
///
/// Handles real-world mobile keyboard quirks such as:
/// - Trailing/extra whitespace from predictive keyboards
/// - Invisible directional/formatting marks and kashida (`\u0640`)
/// - Arabic character variations (`أ/إ/آ` -> `ا`, `ة` -> `ه`, `ى/ئ/ی` -> `ي`, `ؤ` -> `و`, `ک` -> `ك`)
/// - Arabic diacritics (tashkeel)
/// - Eastern Arabic / Persian numerals (`٠-٩`, `۰-۹` -> `0-9`)
/// - Multi-word partial matching in any order (e.g. `"احمد علي"` matches `"أحمد محمد علي"`)
class SmartSearchHelper {
  SmartSearchHelper._();

  static final RegExp _diacriticsAndMarks = RegExp(
    r'[\u064B-\u065F\u0670\u0640\u200B-\u200F\u202A-\u202E\uFEFF\u00AD]',
  );
  static final RegExp _multiWhitespace = RegExp(r'[\s\u00A0]+');
  static final RegExp _phoneSeparators = RegExp(r'[\s\-\(\)\+]+');

  static const Map<String, String> _charMap = {
    'أ': 'ا',
    'إ': 'ا',
    'آ': 'ا',
    'ٱ': 'ا',
    'ة': 'ه',
    'ى': 'ي',
    'ئ': 'ي',
    'ی': 'ي',
    'ؤ': 'و',
    'ک': 'ك',
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
  };

  /// Normalizes Arabic/English text for forgiving substring & token matching.
  static String normalize(String? input) {
    if (input == null || input.isEmpty) return '';

    final cleaned = input
        .replaceAll(_diacriticsAndMarks, '')
        .replaceAll('_', ' ')
        .toLowerCase();

    final buffer = StringBuffer();
    for (int i = 0; i < cleaned.length; i++) {
      final ch = cleaned[i];
      buffer.write(_charMap[ch] ?? ch);
    }

    return buffer.toString().replaceAll(_multiWhitespace, ' ').trim();
  }

  /// Returns `true` if every whitespace-separated word in [query] matches
  /// across the combined candidate [fields] (plus a compact space-free copy
  /// for usernames like `ahmedali` or formatted phone numbers).
  static bool matchesAnyField(String? query, Iterable<String?> fields) {
    final normalizedQuery = normalize(query);
    if (normalizedQuery.isEmpty) return true;

    final tokens =
        normalizedQuery.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return true;

    final fieldBuffer = StringBuffer();
    final compactBuffer = StringBuffer();
    for (final raw in fields) {
      if (raw == null) continue;
      final norm = normalize(raw);
      if (norm.isEmpty) continue;
      if (fieldBuffer.isNotEmpty) fieldBuffer.write(' ');
      fieldBuffer.write(norm);

      final compact = norm.replaceAll(_phoneSeparators, '');
      if (compact.isNotEmpty) {
        if (compactBuffer.isNotEmpty) compactBuffer.write(' ');
        compactBuffer.write(compact);
      }
    }

    final haystack = fieldBuffer.toString();
    final compactHaystack = compactBuffer.toString();
    if (haystack.isEmpty && compactHaystack.isEmpty) return false;

    return tokens.every(
      (token) =>
          haystack.contains(token) ||
          compactHaystack.contains(token.replaceAll(_phoneSeparators, '')),
    );
  }
}
