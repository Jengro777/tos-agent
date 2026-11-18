import 'package:ai_product_publisher/widgets/ui_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  testWidgets('transport settings are grouped below service commitments', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('editor-tab-other')));
    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();

    final serviceCard = find.byKey(const Key('other-services-card'));
    final transportSettings = find.byKey(
      const Key('other-transport-settings-card'),
    );
    final transportType = find.byKey(const Key('transport-type-domestic'));
    final domesticTransport = find.byKey(
      const Key('other-domestic-transport-card'),
    );

    expect(serviceCard, findsOneWidget);
    expect(transportSettings, findsOneWidget);
    expect(transportType, findsOneWidget);
    expect(
      find.descendant(of: serviceCard, matching: transportType),
      findsNothing,
    );
    expect(
      find.descendant(of: transportSettings, matching: transportType),
      findsOneWidget,
    );
    expect(
      tester.getRect(transportSettings).top,
      greaterThanOrEqualTo(tester.getRect(serviceCard).bottom),
    );
    expect(
      tester.getRect(domesticTransport).top,
      greaterThanOrEqualTo(tester.getRect(transportSettings).bottom),
    );

    final baseUnit = tester.widget<AppSelect<String>>(
      find.byKey(const Key('base-unit-select')),
    );
    expect(baseUnit.value, 'PCS');
    expect(baseUnit.items, hasLength(1));
    expect(baseUnit.items.single.value, 'PCS');
    for (final maskKey in [
      'base-unit-disabled-mask',
      'add-parent-unit-disabled-mask',
      'other-compliance-disabled-mask',
      'other-linked-codes-disabled-mask',
    ]) {
      final mask = find.byKey(Key(maskKey));
      await tester.ensureVisible(mask);
      expect(mask, findsOneWidget);
      await tester.tap(mask);
      await tester.pumpAndSettle();
      expect(find.text('开发中，暂不开放'), findsOneWidget);
    }
  });
}
