import 'package:ai_product_publisher/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  testWidgets(
    'AI edit range excludes whole product and whole other information',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(testPublisherApp());
      await tester.pumpAndSettle();

      expect(find.text('商品分类'), findsWidgets);
      await tester.tap(find.byKey(const Key('ai-target-menu')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('ai-target-option-productInfo')),
        findsNothing,
      );
      expect(find.byKey(const Key('ai-target-option-otherInfo')), findsNothing);
      expect(find.text('整个产品信息'), findsNothing);
      await tester.tap(find.byKey(const Key('ai-target-option-productName')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
      await tester.tap(find.byKey(const Key('editor-tab-other')));
      await tester.pumpAndSettle();
      expect(find.text('服务与承诺'), findsWidgets);

      await tester.tap(find.byKey(const Key('other-ai-target-menu')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('other-ai-target-option-otherInfo')),
        findsNothing,
      );
      expect(find.text('整个其它信息'), findsNothing);
    },
  );
}
