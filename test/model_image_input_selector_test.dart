import 'package:ai_product_publisher/services/ai/model_image_input_selector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('samples evenly across a gallery and keeps first and last images', () {
    final images = [for (var index = 0; index < 100; index++) 'image-$index'];

    final selection = selectModelImageInputs(images: images, maxImages: 20);

    expect(selection.images, hasLength(20));
    expect(selection.images.first, 'image-0');
    expect(selection.images.last, 'image-99');
    expect(selection.omittedCount, 80);
    expect(selection.modelLimit, 20);
  });

  test('keeps the request under the encoded image budget', () {
    final images = [
      for (var index = 0; index < 10; index++)
        'https://cdn.example.com/${'x' * 120}/$index.jpg',
    ];

    final selection = selectModelImageInputs(
      images: images,
      maxImages: 10,
      maxJsonBytes: 300,
    );

    expect(selection.images, isNotEmpty);
    expect(selection.images.length, lessThan(images.length));
    expect(selection.images.first, images.first);
  });

  test('deduplicates inputs before applying a model image limit', () {
    final selection = selectModelImageInputs(
      images: ['a', 'a', 'b'],
      maxImages: 20,
    );

    expect(selection.images, ['a', 'b']);
    expect(selection.totalCount, 2);
  });
}
