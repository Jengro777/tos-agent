import 'dart:typed_data';

import 'package:ai_product_publisher/services/media/product_material_validation.dart';
import 'package:ai_product_publisher/services/media/upload_types.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'readable uploaded image satisfies the minimum material requirement',
    () {
      final upload = PickedUpload(
        name: 'nail.png',
        size: 8,
        kind: UploadKind.image,
        bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      );
      expect(
        hasProductImageMaterial(sourceDescription: '', uploads: [upload]),
        isTrue,
      );
    },
  );

  test('remote uploaded image preview satisfies the requirement', () {
    expect(
      hasProductImageMaterial(
        sourceDescription: '',
        uploads: const [
          PickedUpload(
            name: 'nail.jpg',
            size: 0,
            kind: UploadKind.image,
            previewUrl: 'https://cdn.example.com/nail.jpg',
          ),
        ],
      ),
      isTrue,
    );
  });

  test('empty placeholder uploads and non-image files do not count', () {
    for (final upload in [
      const PickedUpload(name: 'empty.jpg', size: 0, kind: UploadKind.image),
      PickedUpload(
        name: 'empty.jpg',
        size: 0,
        kind: UploadKind.image,
        bytes: Uint8List(0),
      ),
      const PickedUpload(
        name: 'local.jpg',
        size: 0,
        kind: UploadKind.image,
        previewUrl: 'blob:browser-local',
      ),
      PickedUpload(
        name: 'products.csv',
        size: 4,
        kind: UploadKind.table,
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      ),
      const PickedUpload(
        name: 'video.mp4',
        size: 20,
        kind: UploadKind.video,
        previewUrl: 'https://cdn.example.com/video.mp4',
      ),
    ]) {
      expect(
        hasProductImageMaterial(sourceDescription: '', uploads: [upload]),
        isFalse,
        reason: '${upload.name} does not contain a readable image',
      );
    }
  });

  for (final source in [
    '',
    '正祥圣诞美甲贴纸，售价0.95元，五款规格',
    'https://shop.example.com/products/123',
    'https://cdn.example.com/catalog.pdf',
    '<img src="undefined"><img src="https://">',
    '<img src="javascript:alert(1)">',
    'ftp://cdn.example.com/nail.jpg',
  ]) {
    test('rejects source without an image reference: $source', () {
      expect(productMaterialImageUrls(source), isEmpty);
      expect(
        hasProductImageMaterial(sourceDescription: source, uploads: const []),
        isFalse,
      );
    });
  }

  test('recognizes an image URL with query and Alibaba thumbnail suffix', () {
    const url =
        'https://cbu01.alicdn.com/img/ibank/nail.jpg_b.jpg?width=800&height=800';
    expect(productMaterialImageUrls('商品图片：$url'), [url]);
    expect(
      hasProductImageMaterial(sourceDescription: url, uploads: const []),
      isTrue,
    );
  });

  test('reads HTML image and CSS gallery references and decodes entities', () {
    const source = '''
<img src="https://cdn.example.com/nail.jpg?a=1&amp;b=2">
<li style="background-image: url(&quot;https://cdn.example.com/side.jpg_b.jpg&quot;);"></li>
''';
    expect(productMaterialImageUrls(source), [
      'https://cdn.example.com/nail.jpg?a=1&b=2',
      'https://cdn.example.com/side.jpg_b.jpg',
    ]);
  });

  test('explicit image contexts support links without filename extensions', () {
    const source = '''
<img src="https://cdn.example.com/image?id=123">
![side view](https://cdn.example.com/render?id=456)
<div style="background-image:url('https://cdn.example.com/asset?id=789')"></div>
''';
    expect(productMaterialImageUrls(source).toSet(), {
      'https://cdn.example.com/image?id=123',
      'https://cdn.example.com/render?id=456',
      'https://cdn.example.com/asset?id=789',
    });
  });

  test('deduplicates repeated gallery and description image references', () {
    const url = 'https://cdn.example.com/nail.webp';
    expect(productMaterialImageUrls('<img src="$url"> $url'), [url]);
  });

  test('removes unsupported or mislabeled local images before upload', () {
    final sanitized = sanitizeProductMaterialUploads([
      PickedUpload(
        name: 'valid.png',
        size: 8,
        kind: UploadKind.image,
        bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      ),
      PickedUpload(
        name: 'animation.gif',
        size: 6,
        kind: UploadKind.image,
        bytes: Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 0x61]),
      ),
      PickedUpload(
        name: 'mislabeled.jpg',
        size: 8,
        kind: UploadKind.image,
        bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      ),
    ]);

    expect(sanitized.uploads.map((item) => item.name), ['valid.png']);
    expect(sanitized.removedImages.map((item) => item.name), [
      'animation.gif',
      'mislabeled.jpg',
    ]);
  });

  test('does not treat unsupported image links or video links as images', () {
    const source = '''
<img src="https://cdn.example.com/nail.gif">
<img src="https://cdn.example.com/nail.avif">
<video src="https://cdn.example.com/demo.mp4"></video>
<img src="https://cdn.example.com/valid.webp">
''';
    expect(productMaterialImageUrls(source), [
      'https://cdn.example.com/valid.webp',
    ]);
  });

  test('extracts video links from HTML, plain text and structured data', () {
    const source = '''
<video src="https://cdn.example.com/demo.mp4?token=1"></video>
https://cdn.example.com/review.webm
{"video_url":"https://cdn.example.com/product.mov"}
''';
    expect(productMaterialVideoUrls(source).toSet(), {
      'https://cdn.example.com/demo.mp4?token=1',
      'https://cdn.example.com/review.webm',
      'https://cdn.example.com/product.mov',
    });
    expect(productMaterialImageUrls(source), isEmpty);
  });
}
