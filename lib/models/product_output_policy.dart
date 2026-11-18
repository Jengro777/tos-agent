/// Checks generated listing copy before it can reach the result or product form.
///
/// Model instructions establish English as the output language. This independent
/// check blocks other writing systems without rejecting common units, punctuation,
/// Latin accents, or opaque supplier and platform identifiers.
class ProductOutputPolicy {
  const ProductOutputPolicy._();

  static final _letter = RegExp(r'\p{Letter}', unicode: true);
  static final _latin = RegExp(r'\p{Script=Latin}', unicode: true);
  static final _imageUrlPath = RegExp(
    r'^\$\.(?:carousel_images|detail_images)\[\d+\]\.url$'
    r'|^\$\.variants\[\d+\]\.image_url$',
  );
  static final _variantSkuPath = RegExp(r'^\$\.variants\[\d+\]\.child_sku$');
  static const _rootIdentifiers = {
    r'$.sku',
    r'$.parent_sku',
    r'$.category_id',
    r'$.brand_id',
  };

  /// Returns JSON paths containing non-Latin copy, including dictionary keys.
  static List<String> violations(Map<String, dynamic> json) {
    final invalid = <String>{};
    _visit(json, r'$', invalid);
    return List.unmodifiable(invalid);
  }

  static void validateEnglishCopy(Map<String, dynamic> json) {
    final invalid = violations(json);
    if (invalid.isNotEmpty) {
      throw FormatException(
        'AI 返回的商品文案必须为英文，以下字段包含非英文文字：${invalid.join(', ')}',
      );
    }
  }

  static void _visit(Object? value, String path, Set<String> invalid) {
    if (value is Map) {
      for (final entry in value.entries) {
        final key = entry.key.toString();
        final childPath = '$path.$key';
        if (_hasNonLatinLetters(key)) invalid.add('$childPath (key)');
        _visit(entry.value, childPath, invalid);
      }
    } else if (value is List) {
      for (var index = 0; index < value.length; index++) {
        _visit(value[index], '$path[$index]', invalid);
      }
    } else if (value is String) {
      if (_rootIdentifiers.contains(path) || _variantSkuPath.hasMatch(path)) {
        return;
      }
      if (_imageUrlPath.hasMatch(path) && _isHttpUrl(value)) {
        return;
      }
      if (_hasNonLatinLetters(value)) invalid.add(path);
    }
  }

  static bool _hasNonLatinLetters(String value) {
    for (final rune in value.runes) {
      final character = String.fromCharCode(rune);
      // The micro sign is a conventional unit symbol, not marketing copy.
      if (rune == 0x00b5) continue;
      if (_letter.hasMatch(character) && !_latin.hasMatch(character)) {
        return true;
      }
    }
    return false;
  }

  static bool _isHttpUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        const ['http', 'https'].contains(uri.scheme) &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !value.contains(RegExp(r'\s'));
  }
}
