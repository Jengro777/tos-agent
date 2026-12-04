import 'package:ai_product_publisher/services/media/product_source_material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reserves prompt and catalog space before allowing source material', () {
    final budget = productSourceCharacterBudget(
      systemPromptCharacters: 17000,
      userPromptCharacters: 2000,
      catalogCharacters: 250000,
      combinedPromptBudget: 900000,
    );

    expect(budget, 581000);
  });

  test('always leaves a bounded source allocation', () {
    expect(
      productSourceCharacterBudget(
        systemPromptCharacters: 1000000,
        userPromptCharacters: 0,
        catalogCharacters: 0,
      ),
      40000,
    );
    expect(
      productSourceCharacterBudget(
        systemPromptCharacters: 0,
        userPromptCharacters: 0,
        catalogCharacters: 0,
      ),
      800000,
    );
  });

  test('leaves ordinary source material unchanged', () {
    const source = '商品：圣诞美甲贴纸\n价格：0.95\n图片：https://x.test/a.jpg';

    final prepared = prepareProductSourceMaterial(source);

    expect(prepared.text, source);
    expect(prepared.compacted, isFalse);
  });

  test(
    'removes page structure from large HTML while keeping product facts',
    () {
      final source =
          '<html><head><style>${'body{color:red}' * 20000}</style></head>'
          '<body><template><div class="layout">商品详情</div></template>'
          '<h1>圣诞雪花美甲贴纸</h1><p>售价：0.95 &amp; 五款规格</p>'
          '<script>${'tracking()' * 20000}</script></body></html>';

      final prepared = prepareProductSourceMaterial(source);

      expect(prepared.compacted, isTrue);
      expect(prepared.text.length, lessThan(source.length ~/ 10));
      expect(prepared.text, contains('圣诞雪花美甲贴纸'));
      expect(prepared.text, contains('售价：0.95 & 五款规格'));
      expect(prepared.text, isNot(contains('body{color:red}')));
      expect(prepared.text, isNot(contains('tracking()')));
    },
  );

  test('bounds text that remains oversized after HTML cleanup', () {
    final source = '<div>${'product-fact ' * 100000}</div>';

    final prepared = prepareProductSourceMaterial(
      source,
      compactThreshold: 100,
      maxCharacters: 1000,
    );

    expect(prepared.text.length, lessThan(1100));
    expect(prepared.text, contains('middle source material omitted'));
  });
}
