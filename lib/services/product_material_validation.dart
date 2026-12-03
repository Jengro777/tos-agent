import 'dart:convert';
import 'dart:math' as math;

import 'upload_types.dart';

const productImageRequiredMessage = '请至少上传一张图片或提供一个图片链接后再开始生成';
const supportedProductImageExtensions = {'jpg', 'jpeg', 'png', 'webp'};

class ProductMaterialSanitization {
  const ProductMaterialSanitization({
    required this.uploads,
    required this.removedImages,
  });

  final List<PickedUpload> uploads;
  final List<PickedUpload> removedImages;
}

/// Drops local images whose extension or file signature is unsupported by the
/// visual models used by the publisher.
ProductMaterialSanitization sanitizeProductMaterialUploads(
  Iterable<PickedUpload> uploads,
) {
  final accepted = <PickedUpload>[];
  final removedImages = <PickedUpload>[];
  for (final upload in uploads) {
    if (upload.isImage && !isSupportedProductImageUpload(upload)) {
      removedImages.add(upload);
    } else {
      accepted.add(upload);
    }
  }
  return ProductMaterialSanitization(
    uploads: List.unmodifiable(accepted),
    removedImages: List.unmodifiable(removedImages),
  );
}

bool isSupportedProductImageUpload(PickedUpload upload) {
  if (!upload.isImage) return false;
  final extension = upload.name.split('.').last.toLowerCase();
  if (!supportedProductImageExtensions.contains(extension)) return false;

  final bytes = upload.bytes;
  if (bytes != null && bytes.isNotEmpty) {
    return imageBytesMatchExtension(extension, bytes);
  }

  final preview = upload.previewUrl?.trim() ?? '';
  if (preview.startsWith('data:')) {
    final comma = preview.indexOf(',');
    final header = comma < 0 ? '' : preview.substring(5, comma).toLowerCase();
    if (!header.startsWith('image/') || !header.contains(';base64')) {
      return false;
    }
    final declaredExtension = header
        .substring('image/'.length)
        .split(';')
        .first;
    if (!supportedProductImageExtensions.contains(declaredExtension) &&
        declaredExtension != 'jpg') {
      return false;
    }
    final prefix = preview.substring(
      comma + 1,
      math.min(comma + 17, preview.length),
    );
    try {
      return imageBytesMatchExtension(extension, base64Decode(prefix));
    } on FormatException {
      return false;
    }
  }

  final uri = Uri.tryParse(preview);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return false;
  }
  final urlExtension = _extension(uri.path);
  return urlExtension.isEmpty ||
      supportedProductImageExtensions.contains(urlExtension);
}

bool imageBytesMatchExtension(String extension, List<int> bytes) {
  bool startsWith(List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var index = 0; index < signature.length; index++) {
      if (bytes[index] != signature[index]) return false;
    }
    return true;
  }

  return switch (extension) {
    'jpg' || 'jpeg' => startsWith(const [0xFF, 0xD8, 0xFF]),
    'png' => startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
    'webp' =>
      bytes.length >= 12 &&
          startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
          bytes[8] == 0x57 &&
          bytes[9] == 0x45 &&
          bytes[10] == 0x42 &&
          bytes[11] == 0x50,
    _ => false,
  };
}

/// Checks user materials before any model request, including image links in CSV.
bool hasProductImageMaterial({
  required String sourceDescription,
  required List<PickedUpload> uploads,
}) {
  if (productMaterialImageUrls(sourceDescription).isNotEmpty) return true;
  for (final upload in uploads) {
    if (upload.isImage && isSupportedProductImageUpload(upload)) {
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
    if (url != null &&
        !_videoExtension.hasMatch(url) &&
        !_unsupportedImageExtension.hasMatch(url)) {
      images.add(url);
    }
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

/// Extracts public video links from pasted text, HTML or structured product
/// data so they can be retained as source videos without being sent as images.
List<String> productMaterialVideoUrls(String source) {
  final text = source
      .replaceAll('&quot;', '"')
      .replaceAll('&#34;', '"')
      .replaceAll('&#x22;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');
  final videos = <String>{};
  void add(String raw) {
    final url = _httpUrl(raw);
    if (url != null) videos.add(url);
  }

  for (final match in _urls.allMatches(text)) {
    final url = _httpUrl(match.group(0)!);
    if (url != null && _videoExtension.hasMatch(url)) videos.add(url);
  }
  for (final tag in _videoTags.allMatches(text)) {
    for (final attr in _videoAttributes.allMatches(tag.group(0)!)) {
      final value = attr.group(1) ?? attr.group(2) ?? attr.group(3) ?? '';
      for (final candidate in value.split(RegExp(r'\s*,\s*'))) {
        add(candidate.trim().split(RegExp(r'\s+')).first);
      }
    }
  }
  for (final match in _jsonVideoLinks.allMatches(text)) {
    add(match.group(1)!);
  }
  return List.unmodifiable(videos);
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

String _extension(String path) {
  final segment = path.split('/').last;
  final dot = segment.lastIndexOf('.');
  return dot < 0 ? '' : segment.substring(dot + 1).toLowerCase();
}

const _textExtensions = {'txt', 'csv', 'tsv', 'json', 'html', 'htm', 'md'};
final _urls = RegExp(r'''https?://[^\s<>"'\\)]+''', caseSensitive: false);
final _imageExtension = RegExp(
  r'\.(?:jpe?g|png|webp)(?:[?#!_]|$)',
  caseSensitive: false,
);
final _unsupportedImageExtension = RegExp(
  r'\.(?:gif|avif|bmp|tiff?|heic|heif|svg)(?:[?#!_]|$)',
  caseSensitive: false,
);
final _videoExtension = RegExp(
  r'\.(?:mp4|m4v|mov|webm|avi|rmvb|m3u8)(?:[?#!_]|$)',
  caseSensitive: false,
);
final _imageTags = RegExp(r'<(?:img|source)\b[^>]*>', caseSensitive: false);
final _videoTags = RegExp(r'<(?:video|source)\b[^>]*>', caseSensitive: false);
final _imageAttributes = RegExp(
  r'''\b(?:src|srcset|data-src|data-original|data-lazy-src)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
  caseSensitive: false,
);
final _videoAttributes = RegExp(
  r'''\b(?:src|data-src|data-original)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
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
final _jsonVideoLinks = RegExp(
  r'''"(?:video_url|videoUrl|video)"\s*:\s*"([^"]+)"''',
  caseSensitive: false,
);
