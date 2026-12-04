import 'package:ai_product_publisher/l10n/app_localizations.dart';
import 'package:ai_product_publisher/widgets/ai_workspace_panel.dart';
import 'package:ai_product_publisher/widgets/material_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_support.dart';

void main() {
  test('uses English keys with Chinese fallbacks', () {
    const english = AppLocalizations(AppLanguage.english);
    const chinese = AppLocalizations(AppLanguage.chinese);

    expect(english.tr('app.brand', 'tospino智能工作台'), 'Tospino AI Workspace');
    expect(english.tr('missing.key', '中文兜底文案'), '中文兜底文案');
    expect(chinese.tr('app.brand', 'tospino智能工作台'), 'tospino智能工作台');
  });

  testWidgets('switches the authenticated workspace to English', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      testPublisherApp(language: AppLanguage.chinese, checkForUpdates: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('发布商品'), findsWidgets);
    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workspace-language-en')));
    await tester.pumpAndSettle();

    expect(find.text('Publish product'), findsWidgets);
    expect(find.text('Drafts'), findsOneWidget);
    expect(find.text('Pending review'), findsOneWidget);
    expect(find.text('Workspace'), findsOneWidget);
    expect(find.text('Product materials'), findsOneWidget);
    expect(find.text('AI product information'), findsOneWidget);
    expect(find.text('Product details'), findsOneWidget);
    expect(find.text('Other details'), findsOneWidget);
    expect(find.text('Basic information'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MaterialPanel),
        matching: find.text('Start generating'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AiWorkspacePanel),
        matching: find.text('Upload materials, then select "Start generating"'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('editor-tab-other')));
    await tester.pumpAndSettle();
    expect(find.text('Unit settings'), findsOneWidget);
    expect(find.text('Weight & dimensions'), findsOneWidget);
    expect(find.text('Services and commitments'), findsWidgets);
    expect(find.text('Shipping & payment'), findsOneWidget);
    expect(find.text('After-sales commitment'), findsOneWidget);
  });

  testWidgets('renders the login page in English', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      testPublisherApp(
        language: AppLanguage.english,
        initialStores: const [],
        checkForUpdates: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Store sign-in'), findsOneWidget);
    expect(find.text('Sign in to workspace'), findsOneWidget);
    expect(find.text('Download app'), findsOneWidget);
    expect(find.text('Password'), findsWidgets);
    expect(find.text('Store account'), findsOneWidget);
    expect(find.text('Test environment · Development only'), findsOneWidget);
  });
}
