import 'package:ai_product_publisher/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  testWidgets(
    'material reset and confirmed generated-info clear are separate',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(testPublisherApp());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('material-product-info-input')),
        '生成前已有的产品素材',
      );
      await tester.pump();
      await tester.tap(find.text('开始生成'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('model-capability-confirm')));
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('material-product-info-input')),
        '只属于产品素材的补充说明',
      );
      await tester.tap(find.byKey(const Key('material-reset')));
      await tester.pumpAndSettle();

      final materialInput = tester.widget<TextField>(
        find.byKey(const Key('material-product-info-input')),
      );
      expect(materialInput.controller?.text, isEmpty);
      expect(_productName(tester), contains('SoundMax'));

      await tester.tap(find.byKey(const Key('generated-info-clear')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('generated-info-clear-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('generated-info-clear-cancel')));
      await tester.pumpAndSettle();
      expect(_productName(tester), contains('SoundMax'));

      await tester.tap(find.byKey(const Key('generated-info-clear')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('generated-info-clear-confirm')));
      await tester.pumpAndSettle();

      expect(_productName(tester), isEmpty);
      expect(find.text('等待开始生成'), findsOneWidget);
    },
  );
}

String _productName(WidgetTester tester) {
  final field = tester.widget<TextField>(
    find.descendant(
      of: find.byKey(const Key('product-name-input')),
      matching: find.byType(TextField),
    ),
  );
  return field.controller?.text ?? '';
}
