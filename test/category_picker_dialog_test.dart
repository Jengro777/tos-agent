import 'package:ai_product_publisher/models/merchant_product.dart';
import 'package:ai_product_publisher/widgets/category_picker_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('searches categories and displays VAT and commission', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    CategoryPickerSelection? selection;
    String? requestedId;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  selection = await showDialog<CategoryPickerSelection>(
                    context: context,
                    builder: (context) => CategoryPickerDialog(
                      categories: _categories,
                      tradeForm: 2,
                      loadRate: (categoryId) async {
                        requestedId = categoryId;
                        return const MerchantCategoryRate(
                          commissionPercentage: 10,
                          localTradeVat: 5,
                          crossborderTradeVat: 1,
                        );
                      },
                    ),
                  );
                },
                child: const Text('打开分类'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开分类'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('category-picker-search')),
      'wireless',
    );
    await tester.pumpAndSettle();
    expect(find.text('Wireless Headphones'), findsOneWidget);
    expect(find.text('Electronics > Audio'), findsOneWidget);

    await tester.tap(find.byKey(const Key('category-search-result-44')));
    await tester.pumpAndSettle();

    expect(requestedId, '44');
    expect(find.text('跨境增值税 1%'), findsOneWidget);
    expect(find.text('抽佣比例 10%'), findsOneWidget);
    expect(
      find.textContaining(
        'Electronics > Audio > Wireless Headphones',
        findRichText: true,
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('category-picker-confirm')));
    await tester.pumpAndSettle();

    expect(selection?.category.id, '44');
    expect(
      selection?.category.path,
      'Electronics > Audio > Wireless Headphones',
    );
    expect(selection?.rate?.crossborderTradeVat, 1);
    expect(selection?.rate?.commissionPercentage, 10);
  });

  testWidgets('browses category columns and displays local VAT', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CategoryPickerDialog(
            categories: _categories,
            tradeForm: 1,
            loadRate: (_) async => const MerchantCategoryRate(
              commissionPercentage: 8,
              localTradeVat: 5,
              crossborderTradeVat: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Electronics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wireless Headphones'));
    await tester.pumpAndSettle();

    expect(find.text('本土增值税 5%'), findsOneWidget);
    expect(find.text('抽佣比例 8%'), findsOneWidget);
  });

  testWidgets('uses zero percent when rates are unavailable', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CategoryPickerDialog(categories: _categories, tradeForm: 2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('跨境增值税 0%'), findsOneWidget);
    expect(find.text('抽佣比例 0%'), findsOneWidget);
  });
}

const _categories = [
  MerchantCategory(id: '44', path: 'Electronics > Audio > Wireless Headphones'),
  MerchantCategory(id: '88', path: 'Beauty > Nail Art > Nail Stickers'),
];
