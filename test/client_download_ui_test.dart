import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/services/platform/client_download_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_support.dart';

void main() {
  testWidgets('login page opens the latest complete client download dialog', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _downloadService();
    addTearDown(service.close);
    await tester.pumpWidget(
      AiProductPublisherApp(clientDownloadService: service),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-client-download')), findsOneWidget);
    await tester.tap(find.byKey(const Key('login-client-download')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text('下载桌面客户端')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('client-download-release')), findsOneWidget);
    expect(find.text('最新完整版本 v9.9.9'), findsOneWidget);
    expect(find.byKey(const Key('client-download-windows')), findsOneWidget);
    expect(
      find.byKey(const Key('client-download-macos-arm64')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('client-download-macos-amd64')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('client-download-linux')), findsOneWidget);
  });

  testWidgets('logged-in workspace exposes client downloads', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _downloadService();
    addTearDown(service.close);
    await tester.pumpWidget(testPublisherApp(clientDownloadService: service));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('workspace-client-download')), findsOneWidget);
    await tester.tap(find.byKey(const Key('workspace-client-download')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text('下载桌面客户端')),
      findsOneWidget,
    );
    expect(find.text('最新完整版本 v9.9.9'), findsOneWidget);
  });
}

ClientDownloadService _downloadService() {
  return ClientDownloadService(
    latestEndpoint: Uri.parse(
      'https://download.example.com/api/client-download/latest',
    ),
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'version': '9.9.9',
          'tag': 'v9.9.9',
          'publishedAt': '2026-11-16T10:00:00Z',
          'assets': {
            for (final platform in [
              'windows',
              'macos-amd64',
              'macos-arm64',
              'linux',
            ])
              platform: {
                'name': 'tospino-agent-$platform',
                'size': 1024 * 1024,
                'downloadUrl':
                    'https://download.example.com/api/client-download/v9.9.9/$platform',
              },
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
    openUri: (_) async => true,
  );
}
