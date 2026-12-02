import 'package:ai_product_publisher/widgets/prompt_editor_dialog.dart';
import 'package:ai_product_publisher/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

void main() {
  testWidgets('workspace menu opens store switching and Prompt page', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testPublisherApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sidebar-nav-2')), findsOneWidget);
    expect(find.byKey(const Key('sidebar-nav-3')), findsNothing);
    expect(find.byKey(const Key('app-version-label')), findsOneWidget);
    expect(find.textContaining('版本号'), findsOneWidget);
    final versionRect = tester.getRect(
      find.byKey(const Key('app-version-label')),
    );
    expect(versionRect.left, lessThan(216));
    expect(versionRect.bottom, greaterThan(860));

    await tester.tap(find.byKey(const Key('store-switcher-card')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('workspace-menu-stores')), findsOneWidget);
    expect(find.text('店铺切换'), findsOneWidget);
    expect(find.byKey(const Key('workspace-menu-prompt')), findsOneWidget);
    expect(find.byKey(const Key('workspace-menu-model')), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.byKey(const Key('store-logo-fallback')), findsWidgets);
    expect(
      tester
          .widget<Icon>(find.byKey(const Key('workspace-menu-store-icon')))
          .color,
      AppColors.textMuted,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('workspace-store-name'))).data,
      'Tospino Test Store',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('workspace-store-登录账号'))).data,
      'test-store',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('workspace-store-店铺编码'))).data,
      'SC-0001',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('workspace-store-店铺 ID'))).data,
      '10001',
    );
    expect(
      tester.getRect(find.byKey(const Key('workspace-menu-model'))).bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const Key('store-switcher-card'))).top,
      ),
    );

    await tester.tap(find.byKey(const Key('workspace-menu-prompt')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prompt-page')), findsOneWidget);
    expect(find.text('系统 Prompt'), findsWidgets);
    expect(find.byKey(const Key('prompt-kind-publish')), findsOneWidget);
    expect(find.byKey(const Key('prompt-kind-assistant')), findsOneWidget);
    expect(find.text('发布商品系统 Prompt'), findsOneWidget);
    expect(find.byKey(const Key('prompt-page-preview')), findsOneWidget);
    expect(find.textContaining('核心原则'), findsOneWidget);
    expect(find.byKey(const Key('prompt-page-editor')), findsNothing);
    expect(
      find.byKey(const Key('prompt-response-json-toggle')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('prompt-response-json-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prompt-response-json')), findsOneWidget);
    expect(find.textContaining('"oneOf"'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prompt-response-json-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('prompt-page-edit-tab')));
    await tester.pumpAndSettle();
    final systemPromptField = tester.widget<TextField>(
      find.byKey(const Key('prompt-page-editor')),
    );
    expect(
      systemPromptField.controller?.text,
      defaultPublishProductSystemPrompt,
    );
    final editorSize = tester.getSize(
      find.byKey(const Key('prompt-page-editor')),
    );
    expect(editorSize.height, greaterThan(450));
    expect(editorSize.width, greaterThan(1000));

    const customPrompt = '只在当前会话使用的自定义 Prompt。';
    await tester.enterText(
      find.byKey(const Key('prompt-page-editor')),
      customPrompt,
    );
    await tester.tap(find.byKey(const Key('prompt-page-save')));
    await tester.pumpAndSettle();
    expect(find.text('已同步'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prompt-page-preview-tab')));
    await tester.pumpAndSettle();
    expect(find.text(customPrompt), findsOneWidget);

    await tester.tap(find.byKey(const Key('prompt-kind-assistant')));
    await tester.pumpAndSettle();
    expect(find.text('AI 优化助手系统 Prompt'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prompt-response-json-toggle')));
    await tester.pumpAndSettle();
    expect(find.textContaining('"status"'), findsOneWidget);
    await tester.tap(find.byKey(const Key('prompt-response-json-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('prompt-page-edit-tab')));
    await tester.pumpAndSettle();
    final assistantPromptField = tester.widget<TextField>(
      find.byKey(const Key('prompt-page-editor')),
    );
    expect(assistantPromptField.controller?.text, defaultAssistantSystemPrompt);

    const customAssistantPrompt = '只修改当前选中的具体商品字段。';
    await tester.enterText(
      find.byKey(const Key('prompt-page-editor')),
      customAssistantPrompt,
    );
    await tester.tap(find.byKey(const Key('prompt-page-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('prompt-page-preview-tab')));
    await tester.pumpAndSettle();
    expect(find.text(customAssistantPrompt), findsOneWidget);

    await tester.tap(find.byKey(const Key('prompt-kind-publish')));
    await tester.pumpAndSettle();
    expect(find.text(customPrompt), findsOneWidget);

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
    expect(promptField.controller?.text, defaultUserPrompt);
    expect(find.text('用户 Prompt'), findsOneWidget);

    const userPrompt = '重点关注欧美市场，语气简洁。';
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      userPrompt,
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('material-prompt-button')));
    await tester.pumpAndSettle();

    final reopenedField = tester.widget<TextField>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
    );
    expect(reopenedField.controller?.text, userPrompt);

    await tester.tap(find.text('恢复默认'));
    await tester.pumpAndSettle();
    final restoredField = tester.widget<TextField>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
    );
    expect(restoredField.controller?.text, defaultUserPrompt);
  });
}
