import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  testWidgets('category AI optimization does not modify product title', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      '无线蓝牙耳机商品素材',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ai-target-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-target-option-productCategory')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ai-chat-open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('ai-chat-input')), '优化商品分类');
    await tester.tap(find.byKey(const Key('ai-chat-send')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Prepared scoped product copy changes.'),
      findsOneWidget,
    );
    expect(_fieldText(tester, 'product-name-input'), isEmpty);
    expect(_fieldText(tester, 'product-title-input'), isEmpty);
    expect(find.text('数码产品 > 耳机 > 无线耳机'), findsOneWidget);
    expect(
      find.text('This out-of-scope title must not be applied'),
      findsNothing,
    );
  });
}

String _fieldText(WidgetTester tester, String key) {
  final field = tester.widget<TextField>(
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField)),
  );
  return field.controller?.text ?? '';
}
