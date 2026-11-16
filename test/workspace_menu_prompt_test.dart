import 'package:ai_product_publisher/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('workspace menu opens store switching and Prompt page', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AiProductPublisherApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sidebar-nav-2')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-nav-3')), findsNothing);

    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('workspace-menu-stores')), findsOneWidget);
    expect(find.text('店铺切换'), findsOneWidget);
    expect(find.byKey(const Key('workspace-menu-prompt')), findsOneWidget);
    expect(find.byKey(const Key('workspace-menu-model')), findsOneWidget);

    await tester.tap(find.byKey(const Key('workspace-menu-prompt')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prompt-page')), findsOneWidget);
    expect(find.text('Prompt 管理'), findsOneWidget);
    expect(find.text('System Prompt'), findsOneWidget);

    const customPrompt = '只在当前会话使用的自定义 Prompt。';
    await tester.enterText(
      find.byKey(const Key('prompt-page-editor')),
      customPrompt,
    );
    await tester.tap(find.byKey(const Key('prompt-page-save')));
    await tester.pumpAndSettle();
    expect(find.text('已同步'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sidebar-nav-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('material-prompt-button')));
    await tester.pumpAndSettle();

    final promptField = tester.widget<TextField>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
    );
    expect(promptField.controller?.text, customPrompt);
  });
}
