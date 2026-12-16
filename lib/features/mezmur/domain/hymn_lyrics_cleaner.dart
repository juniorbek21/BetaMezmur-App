String cleanHymnLyrics(String html) {
  var text = html;

  // Preserve visible text inside HTML links.
  text = text.replaceAllMapped(
    RegExp(r'<a\b[^>]*>(.*?)</a>', caseSensitive: false, dotAll: true),
    (match) => match.group(1) ?? '',
  );

  // Convert HTML line breaks into normal line breaks.
  text = text.replaceAll(RegExp(r'<br\s*/?\s*>', caseSensitive: false), '\n');

  // Convert paragraph and block endings into line breaks.
  text = text.replaceAll(
    RegExp(r'</(p|div|blockquote|h[1-6]|li)\s*>', caseSensitive: false),
    '\n',
  );

  // Format list items.
  text = text.replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ');

  // Remove remaining HTML tags.
  text = text.replaceAll(RegExp(r'<[^>]*>'), '');

  // Decode common HTML entities.
  const entities = {
    '&nbsp;': ' ',
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&apos;': "'",
    '&#39;': "'",
  };

  entities.forEach((entity, replacement) {
    text = text.replaceAll(entity, replacement);
  });

  // Decode numeric HTML entities.
  text = text.replaceAllMapped(RegExp(r'&#(x[0-9a-fA-F]+|\d+);'), (match) {
    final value = match.group(1)!;
    final codePoint = value.startsWith('x')
        ? int.tryParse(value.substring(1), radix: 16)
        : int.tryParse(value);

    return codePoint == null
        ? match.group(0)!
        : String.fromCharCode(codePoint);
  });

  // Remove URLs only, never the surrounding lyric text.
  text = text.replaceAll(
    RegExp(r'(https?://|www\.)[^\s<]+', caseSensitive: false),
    '',
  );

  // Remove emojis and emoji-related symbols.
  text = text.replaceAll(
    RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}\u{1F1E6}-\u{1F1FF}]',
      unicode: true,
    ),
    '',
  );

  // Clean up unnecessary spaces while preserving stanza gaps.
  text = text.replaceAll('\r\n', '\n');
  text = text.replaceAll(RegExp(r'[ \t]+\n'), '\n');
  text = text.replaceAll(RegExp(r'\n{3,}'), '\n\n');

  return text.trim();
}
