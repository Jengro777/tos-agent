import 'dart:convert';

import 'package:ai_product_publisher/services/client_download_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'loads the latest complete client release and resolves asset URLs',
    () async {
      Uri? openedUri;
      final service = ClientDownloadService(
        latestEndpoint: Uri.parse(
          'https://download.example.com/api/client-download/latest',
        ),
        client: MockClient((request) async {
          expect(
            request.url.toString(),
            'https://download.example.com/api/client-download/latest',
          );
          return http.Response(
            jsonEncode({
              'version': '9.9.9',
              'tag': 'v9.9.9',
              'publishedAt': '2026-11-16T10:00:00Z',
              'assets': {
                'windows': {
                  'name': 'setup.exe',
                  'size': 128,
                  'downloadUrl':
                      'https://download.example.com/api/client-download/v9.9.9/windows',
                },
                'linux': {
                  'name': 'client.deb',
                  'size': 64,
                  'downloadUrl': '/api/client-download/v9.9.9/linux',
                },
              },
            }),
            200,
          );
        }),
        openUri: (uri) async {
          openedUri = uri;
          return true;
        },
      );
      addTearDown(service.close);

      final release = await service.fetchLatestRelease();

      expect(release.version, '9.9.9');
      expect(release.tag, 'v9.9.9');
      expect(release.assets['windows']?.size, 128);
      expect(
        release.assets['linux']?.uri.toString(),
        'https://download.example.com/api/client-download/v9.9.9/linux',
      );

      await service.openDownload(release.assets['windows']!);
      expect(
        openedUri.toString(),
        'https://download.example.com/api/client-download/v9.9.9/windows',
      );
    },
  );

  test('surfaces the server error when no complete release exists', () async {
    final service = ClientDownloadService(
      latestEndpoint: Uri.parse(
        'https://download.example.com/api/client-download/latest',
      ),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'error': '当前没有完整版本'}),
          404,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    addTearDown(service.close);

    await expectLater(
      service.fetchLatestRelease(),
      throwsA(
        isA<ClientDownloadException>().having(
          (error) => error.message,
          'message',
          '当前没有完整版本',
        ),
      ),
    );
  });
}
