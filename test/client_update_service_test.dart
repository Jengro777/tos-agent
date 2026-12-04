import 'dart:convert';

import 'package:ai_product_publisher/services/platform/client_download_service.dart';
import 'package:ai_product_publisher/services/platform/client_update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'returns the current platform asset when a newer release exists',
    () async {
      final downloadService = _downloadService(version: '1.4.0');
      addTearDown(downloadService.close);
      final updateService = ClientUpdateService(
        downloadService: downloadService,
      );

      final update = await updateService.check(
        currentVersion: '1.3.9',
        platform: 'macos-arm64',
      );

      expect(update, isNotNull);
      expect(update!.currentVersion, '1.3.9');
      expect(update.release.version, '1.4.0');
      expect(update.kind, ClientUpdateKind.desktop);
      expect(update.asset!.platform, 'macos-arm64');
    },
  );

  test(
    'returns a web refresh update without selecting a desktop package',
    () async {
      final downloadService = _downloadService(version: '1.4.0');
      addTearDown(downloadService.close);
      final updateService = ClientUpdateService(
        downloadService: downloadService,
      );

      final update = await updateService.check(
        currentVersion: '1.3.9',
        platform: 'web',
      );

      expect(update, isNotNull);
      expect(update!.kind, ClientUpdateKind.web);
      expect(update.isWeb, isTrue);
      expect(update.asset, isNull);
    },
  );

  test(
    'does not prompt when the installed release is current or newer',
    () async {
      final downloadService = _downloadService(version: '1.4.0');
      addTearDown(downloadService.close);
      final updateService = ClientUpdateService(
        downloadService: downloadService,
      );

      expect(
        await updateService.check(currentVersion: '1.4.0', platform: 'windows'),
        isNull,
      );
      expect(
        await updateService.check(
          currentVersion: '1.10.0',
          platform: 'windows',
        ),
        isNull,
      );
    },
  );

  test('skips unsupported platforms and non-release builds', () async {
    var requested = false;
    final downloadService = ClientDownloadService(
      latestEndpoint: Uri.parse('https://updates.example.com/latest'),
      client: MockClient((_) async {
        requested = true;
        return http.Response('{}', 500);
      }),
    );
    addTearDown(downloadService.close);
    final updateService = ClientUpdateService(
      downloadService: downloadService,
      platformProvider: () => null,
    );

    expect(await updateService.check(currentVersion: '1.0.0'), isNull);
    expect(
      await updateService.check(currentVersion: 'dev', platform: 'windows'),
      isNull,
    );
    expect(requested, isFalse);
  });
}

ClientDownloadService _downloadService({required String version}) {
  return ClientDownloadService(
    latestEndpoint: Uri.parse('https://updates.example.com/latest'),
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'version': version,
          'tag': 'v$version',
          'assets': {
            for (final platform in [
              'windows',
              'macos-amd64',
              'macos-arm64',
              'linux',
            ])
              platform: {
                'name': '$platform-package',
                'size': 1024,
                'downloadUrl': 'https://updates.example.com/$platform',
              },
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    ),
  );
}
