class PreparedProductSourceMaterial {
  const PreparedProductSourceMaterial({
    required this.text,
    required this.originalCharacters,
  });

  final String text;
  final int originalCharacters;

  bool get compacted => text.length != originalCharacters;
}

int productSourceCharacterBudget({
  required int systemPromptCharacters,
  required int userPromptCharacters,
  required int catalogCharacters,
  int combinedPromptBudget = 900000,
  int minimumSourceCharacters = 40000,
  int maximumSourceCharacters = 800000,
}) {
  final reserved =
      systemPromptCharacters + userPromptCharacters + catalogCharacters + 50000;
  return (combinedPromptBudget - reserved)
      .clamp(minimumSourceCharacters, maximumSourceCharacters)
      .toInt();
}

/// Removes page structure that carries no product facts before model input.
///
/// Small source material is returned unchanged so uploaded text, CSV and JSON
/// remain byte-for-byte stable. Large HTML pages are usually dominated by class
/// names, scripts and repeated layout nodes rather than product facts.
PreparedProductSourceMaterial prepareProductSourceMaterial(
  String source, {
  int compactThreshold = 120000,
  int maxCharacters = 800000,
}) {
  final originalCharacters = source.length;
  if (source.trim().isEmpty || originalCharacters <= compactThreshold) {
    return PreparedProductSourceMaterial(
      text: source,
      originalCharacters: originalCharacters,
    );
  }

  var text = source
      .replaceAll(_htmlComments, ' ')
      .replaceAll(_ignoredHtmlBlocks, ' ')
      .replaceAll(_htmlBlockBoundaries, '\n')
      .replaceAll(_htmlTags, ' ');
  text = _decodeEntities(text)
      .replaceAll(RegExp(r'[ \t\f\v]+'), ' ')
      .replaceAll(RegExp(r' *\n *'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  if (text.length > maxCharacters) {
    final headLength = (maxCharacters * 0.65).floor();
    final tailLength = maxCharacters - headLength;
    text =
        '${text.substring(0, headLength)}\n'
        '[middle source material omitted because it exceeded the model limit]\n'
        '${text.substring(text.length - tailLength)}';
  }
  return PreparedProductSourceMaterial(
    text: text,
    originalCharacters: originalCharacters,
  );
}

String _decodeEntities(String value) {
  var result = value
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#34;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'");
  result = result.replaceAllMapped(_numericEntity, (match) {
    final raw = match.group(1)!;
    final radix = raw.startsWith('x') ? 16 : 10;
    final digits = raw.startsWith('x') ? raw.substring(1) : raw;
    final codePoint = int.tryParse(digits, radix: radix);
    return codePoint != null && codePoint > 0 && codePoint <= 0x10FFFF
        ? String.fromCharCode(codePoint)
        : match.group(0)!;
  });
  return result;
}

final _htmlComments = RegExp(r'<!--[\s\S]*?-->');
final _ignoredHtmlBlocks = RegExp(
  r'''<\s*(?:script|style|noscript)\b[^>]*>[\s\S]*?<\s*/\s*(?:script|style|noscript)\s*>''',
  caseSensitive: false,
);
final _htmlBlockBoundaries = RegExp(
  r'''</?\s*(?:address|article|aside|blockquote|br|dd|div|dl|dt|fieldset|figcaption|figure|footer|form|h[1-6]|header|hr|li|main|nav|ol|p|pre|section|table|tbody|td|tfoot|th|thead|title|tr|ul)\b[^>]*>''',
  caseSensitive: false,
);
final _htmlTags = RegExp(r'<[^>]+>');
final _numericEntity = RegExp(r'&#(x[0-9a-fA-F]+|[0-9]+);');
