import 'package:ai_product_publisher/widgets/material_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('keeps material content separate for multiple products', (
    tester,
  ) async {
    final changedProducts = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 520,
            height: 820,
            child: MaterialPanel(
              desktop: true,
              onMessage: (_) {},
              isAnalyzing: false,
              isAnalysisComplete: false,
              onAnalyze: () {},
              onOpenPrompt: () {},
              onMaterialAvailabilityChanged: (_) {},
              onProductChanged: changedProducts.add,
              inputCharacterLimit: 180000,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('商品 A'), findsOneWidget);
    expect(find.text('商品 B'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      '商品 A 的素材说明',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('material-product-add')));
    await tester.pumpAndSettle();

    expect(find.text('商品 B'), findsOneWidget);
    expect(changedProducts, ['商品 B']);
    expect(_materialText(tester), isEmpty);
    await tester.enterText(
      find.byKey(const Key('material-product-info-input')),
      '商品 B 的素材说明',
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('material-product-tab-0')));
    await tester.pumpAndSettle();

    expect(changedProducts, ['商品 B', '商品 A']);
    expect(_materialText(tester), '商品 A 的素材说明');

    await tester.tap(find.byKey(const Key('material-product-tab-1')));
    await tester.pumpAndSettle();

    expect(_materialText(tester), '商品 B 的素材说明');
  });
}

String _materialText(WidgetTester tester) {
  final input = tester.widget<TextField>(
    find.byKey(const Key('material-product-info-input')),
  );
  return input.controller?.text ?? '';
}
