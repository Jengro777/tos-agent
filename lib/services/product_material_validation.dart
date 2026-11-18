import 'dart:convert';

import 'upload_types.dart';

const productImageRequiredMessage = '请至少上传一张图片或提供一个图片链接后再开始生成';

/// Checks user materials before any model request, including image links in CSV.
bool hasProductImageMaterial({
  required String sourceDescription,
  required List<PickedUpload> uploads,
}) {
  if (productMaterialImageUrls(sourceDescription).isNotEmpty) return true;
  for (final upload in uploads) {
    if (upload.isImage &&
        ((upload.bytes?.isNotEmpty ?? false) ||
            _httpUrl(upload.previewUrl ?? '') != null)) {
      return true;
    }
    final extension = upload.name.split('.').last.toLowerCase();
    if (!_textExtensions.contains(extension) || upload.bytes == null) continue;
    try {
      if (productMaterialImageUrls(utf8.decode(upload.bytes!)).isNotEmpty) {
        return true;
      }
    } on FormatException {
      // Binary/unreadable files cannot supply a usable image link.
    }
  }
  return false;
}

/// Extracts image links rather than accepting arbitrary product/webpage URLs.
/// Extensionless links are supported in explicit img/CSS/Markdown/JSON contexts.
List<String> productMaterialImageUrls(String source) {
  final text = source
      .replaceAll('&quot;', '"')
      .replaceAll('&#34;', '"')
      .replaceAll('&#x22;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
  final images = <String>{};
  void add(String raw) {
    final url = _httpUrl(raw);
    if (url != null) images.add(url);
  }

  for (final match in _urls.allMatches(text)) {
    final url = _httpUrl(match.group(0)!);
    if (url != null && _imageExtension.hasMatch(url)) images.add(url);
  }
  for (final tag in _imageTags.allMatches(text)) {
    for (final attr in _imageAttributes.allMatches(tag.group(0)!)) {
      final value = attr.group(1) ?? attr.group(2) ?? attr.group(3) ?? '';
      for (final candidate in value.split(RegExp(r'\s*,\s*'))) {
        add(candidate.trim().split(RegExp(r'\s+')).first);
      }
    }
  }
  for (final match in _cssImages.allMatches(text)) {
    add(match.group(1) ?? match.group(2) ?? match.group(3) ?? '');
  }
  for (final match in _markdownImages.allMatches(text)) {
    add(match.group(1)!);
  }
  for (final match in _jsonImageLinks.allMatches(text)) {
    add(match.group(1)!);
  }
  return List.unmodifiable(images);
}

String? _httpUrl(String raw) {
  var value = raw.trim();
  if (value.startsWith('//')) value = 'https:$value';
  value = value.replaceFirst(RegExp(r'[.,;!，。；！？]+$'), '');
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !const ['http', 'https'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      value.contains(RegExp(r'\s'))) {
    return null;
  }
  return value;
}

const _textExtensions = {'txt', 'csv', 'tsv', 'json', 'html', 'htm', 'md'};
final _urls = RegExp(r'''https?://[^\s<>"'\\)]+''', caseSensitive: false);
final _imageExtension = RegExp(
  r'\.(?:jpe?g|png|webp|gif|avif|bmp)(?:[?#!_]|$)',
  caseSensitive: false,
);
final _imageTags = RegExp(r'<(?:img|source)\b[^>]*>', caseSensitive: false);
final _imageAttributes = RegExp(
  r'''\b(?:src|srcset|data-src|data-original|data-lazy-src)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
  caseSensitive: false,
);
final _cssImages = RegExp(
  r'''url\(\s*(?:"([^"]*)"|'([^']*)'|([^\s)]+))\s*\)''',
  caseSensitive: false,
);
final _markdownImages = RegExp(
  r'''!\[[^\]]*\]\(<?([^\s)>]+)>?(?:\s+[^)]*)?\)''',
);
final _jsonImageLinks = RegExp(
  r'''"(?:image_url|imgUrl|imageUrl|picture|thumbnail_url)"\s*:\s*"([^"]+)"''',
  caseSensitive: false,
);
