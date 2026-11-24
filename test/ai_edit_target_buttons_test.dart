import 'package:ai_product_publisher/widgets/ui_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  testWidgets('every AI edit target exposes the selected marker', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    const productTargetKeys = [
      'ai-select-product-category',
      'ai-select-product-name',
      'ai-select-product-essentials',
      'ai-select-product-codes',
      'ai-select-product-skus',
      'ai-select-product-attributes',
      'ai-select-product-keywords',
      'ai-select-product-bullets',
      'ai-select-product-media',
      'ai-select-product-video',
      'ai-select-product-images',
      'ai-select-product-detail-images',
    ];
    for (final targetKey in productTargetKeys) {
      await _expectSelectableTarget(tester, targetKey);
    }

    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();

    const otherTargetKeys = [
      'ai-select-other-units',
      'ai-select-other-weight-dimensions',
      'ai-select-other-services',
      'ai-select-other-domestic-transport',
      'ai-select-other-cross-border-transport',
      'ai-select-other-after-sale',
      'ai-select-other-sources-pricing',
    ];
    for (final targetKey in otherTargetKeys) {
      await _expectSelectableTarget(tester, targetKey);
    }

    for (final targetKey in [
      'ai-select-other-compliance',
      'ai-select-other-linked-codes',
    ]) {
      await _expectLockedTarget(tester, targetKey);
    }
  });

  testWidgets('video generation requires selecting the product video target', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    final generateVideo = find.byKey(const Key('product-video-generate'));
    expect(generateVideo, findsNothing);

    final videoTarget = find.byKey(const Key('ai-select-product-video'));
    await tester.ensureVisible(videoTarget);
    await tester.tap(videoTarget);
    await tester.pumpAndSettle();

    expect(generateVideo, findsOneWidget);

    final categoryTarget = find.byKey(const Key('ai-select-product-category'));
    await tester.ensureVisible(categoryTarget);
    await tester.tap(categoryTarget);
    await tester.pumpAndSettle();

    expect(generateVideo, findsNothing);
  });
}

Future<void> _expectSelectableTarget(
  WidgetTester tester,
  String targetKey,
) async {
  final finder = find.byKey(Key(targetKey));
  await tester.ensureVisible(finder);
  expect(finder, findsOneWidget);

  await tester.tap(finder);
  await tester.pumpAndSettle();

  expect(tester.widget<AiEditTargetButton>(finder).selected, isTrue);
  expect(
    find.descendant(of: finder, matching: find.text('AI 编辑中')),
    findsOneWidget,
  );
}

Future<void> _expectLockedTarget(WidgetTester tester, String targetKey) async {
  final finder = find.byKey(Key(targetKey));
  await tester.ensureVisible(finder);
  expect(finder, findsOneWidget);

  await tester.tap(finder, warnIfMissed: false);
  await tester.pumpAndSettle();

  expect(tester.widget<AiEditTargetButton>(finder).selected, isFalse);
  expect(
    find.descendant(of: finder, matching: find.text('AI 编辑')),
    findsOneWidget,
  );
}
