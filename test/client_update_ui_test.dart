import 'dart:convert';

import 'package:ai_product_publisher/app.dart';
import 'package:ai_product_publisher/services/platform/client_download_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'desktop client checks for updates and offers the latest package',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Uri? openedUri;
      final service = _downloadService((uri) => openedUri = uri);
      addTearDown(service.close);
      await tester.pumpWidget(
        AiProductPublisherApp(
          clientDownloadService: service,
          currentVersion: '1.2.3',
          updatePlatform: 'macos-arm64',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('client-update-dialog')), findsOneWidget);
      expect(find.text('发现新版本'), findsOneWidget);
      expect(find.text('Tospino Agent v1.2.4 已可下载'), findsOneWidget);
      expect(find.text('v1.2.3'), findsOneWidget);
      expect(find.text('v1.2.4'), findsOneWidget);

      await tester.tap(find.byKey(const Key('client-update-download')));
      await tester.pumpAndSettle();

      expect(
        openedUri.toString(),
        'https://updates.example.com/api/client-download/v1.2.4/macos-arm64',
      );
      expect(find.textContaining('下载页面已打开'), findsOneWidget);
    },
  );

  testWidgets('does not show the update prompt for the latest version', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _downloadService();
    addTearDown(service.close);
    await tester.pumpWidget(
      AiProductPublisherApp(
        clientDownloadService: service,
        currentVersion: '1.2.4',
        updatePlatform: 'windows',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('client-update-dialog')), findsNothing);
    expect(find.byKey(const Key('global-login-page')), findsOneWidget);
  });

  testWidgets('web client prompts the user to refresh the current page', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var refreshed = false;
    var openedDownload = false;
    final service = _downloadService((_) => openedDownload = true);
    addTearDown(service.close);
    await tester.pumpWidget(
      AiProductPublisherApp(
        clientDownloadService: service,
        currentVersion: '1.2.3',
        updatePlatform: 'web',
        refreshPage: () async {
          refreshed = true;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('client-update-dialog')), findsOneWidget);
    expect(find.text('Tospino Agent v1.2.4 已可更新'), findsOneWidget);
    expect(find.textContaining('尚未保存的内容可能会丢失'), findsOneWidget);
    expect(find.byKey(const Key('client-update-refresh')), findsOneWidget);
    expect(find.byKey(const Key('client-update-download')), findsNothing);

    await tester.tap(find.byKey(const Key('client-update-refresh')));
    await tester.pumpAndSettle();

    expect(refreshed, isTrue);
    expect(openedDownload, isFalse);
    expect(find.text('页面已刷新'), findsOneWidget);
    expect(find.textContaining('页面已请求刷新'), findsOneWidget);
  });
}

ClientDownloadService _downloadService([ValueChanged<Uri>? onOpen]) {
  return ClientDownloadService(
    latestEndpoint: Uri.parse(
      'https://updates.example.com/api/client-download/latest',
    ),
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'version': '1.2.4',
          'tag': 'v1.2.4',
          'assets': {
            for (final platform in [
              'windows',
              'macos-amd64',
              'macos-arm64',
              'linux',
            ])
              platform: {
                'name': 'tospino-agent-$platform',
                'size': 1024,
                'downloadUrl':
                    'https://updates.example.com/api/client-download/v1.2.4/$platform',
              },
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
    openUri: (uri) async {
      onOpen?.call(uri);
      return true;
    },
  );
}
