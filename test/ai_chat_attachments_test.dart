import 'package:ai_product_publisher/controllers/ai_chat_controller.dart';
import 'package:ai_product_publisher/models/ai_optimization.dart';
import 'package:ai_product_publisher/services/media/upload_types.dart';
import 'package:ai_product_publisher/widgets/ai_chat_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('directly adds files and folders to the AI composer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(500, 820);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AiChatController();
    AiChatRequest? receivedRequest;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiChatPanel(
            controller: controller,
            onOptimize: (_, _) {},
            onRequest: (request) async {
              receivedRequest = request;
              return AiChatReply(
                summary: '已接收 ${request.attachments.length} 个附件并完成分析。',
              );
            },
            hasProductMaterials: true,
            hasSelectedProductTarget: true,
            hasSelectedOtherTarget: true,
            pickFiles: () async => const [
              PickedUpload(
                name: 'photo.png',
                size: 1024,
                kind: UploadKind.image,
              ),
              PickedUpload(
                name: 'demo.mp4',
                size: 2048000,
                kind: UploadKind.video,
              ),
              PickedUpload(
                name: 'spec.pdf',
                size: 4096,
                kind: UploadKind.document,
              ),
            ],
            pickFolder: () async => const [
              PickedUpload(
                name: 'catalog/details.csv',
                size: 2048,
                kind: UploadKind.table,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ai-chat-attach-menu')), findsNothing);

    await tester.tap(find.byKey(const Key('ai-chat-add-attachment')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai-chat-attachment-0')), findsOneWidget);
    expect(find.text('demo.mp4'), findsOneWidget);
    expect(find.text('spec.pdf'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ai-chat-add-folder')));
    await tester.pumpAndSettle();
    expect(find.text('catalog/details.csv'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ai-chat-send')));
    await tester.pump();
    expect(find.text('请分析我上传的附件。'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.textContaining('已接收 4 个附件'), findsOneWidget);
    expect(receivedRequest?.attachments, hasLength(4));
  });
}
