import 'package:ai_product_publisher/widgets/prompt_editor_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'default publish prompt stays concise and keeps core business rules',
    () {
      expect(defaultPublishProductSystemPrompt.length, lessThan(2500));
      expect(
        defaultPublishProductSystemPrompt,
        contains('verified_image_urls'),
      );
      expect(defaultPublishProductSystemPrompt, contains('category_catalog'));
      expect(defaultPublishProductSystemPrompt, contains('key_features'));
      expect(defaultPublishProductSystemPrompt, contains('轮播图最低 5 张'));
      expect(defaultPublishProductSystemPrompt, contains('详情图最低 5 张'));
      expect(defaultPublishProductSystemPrompt, contains('不足 5 张时使用全部合格图片'));
      expect(defaultPublishProductSystemPrompt, contains('JSON Schema'));
      expect(defaultPublishProductSystemPrompt, contains('内容准确、完整优先'));
    },
  );

  test('detailed publish prompt keeps the same minimum image counts', () {
    expect(detailedPublishProductSystemPrompt, contains('轮播图最低 5 张'));
    expect(detailedPublishProductSystemPrompt, contains('详情图最低 5 张'));
    expect(
      detailedPublishProductSystemPrompt,
      contains('carousel_images 必须为 5 条'),
    );
    expect(
      detailedPublishProductSystemPrompt,
      contains('detail_images 必须为 5 至 7 条'),
    );
  });

  test('default user prompt delegates detail policy to base guardrails', () {
    expect(defaultUserPrompt.length, lessThan(300));
    expect(defaultUserPrompt, contains('source_material'));
    expect(defaultUserPrompt, contains('不编造'));
    expect(defaultUserPrompt, contains('自然英文概括'));
  });
}
