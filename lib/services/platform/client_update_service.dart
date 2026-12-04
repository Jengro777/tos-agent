import '../../app_version.dart';
import '../../models/client_release.dart';
import 'client_download_service.dart';
import 'client_platform.dart';

enum ClientUpdateKind { desktop, web }

class ClientUpdate {
  const ClientUpdate({
    required this.currentVersion,
    required this.release,
    required this.kind,
    required this.asset,
  });

  final String currentVersion;
  final ClientRelease release;
  final ClientUpdateKind kind;
  final ClientDownloadAsset? asset;

  bool get isWeb => kind == ClientUpdateKind.web;
}

class ClientUpdateService {
  ClientUpdateService({
    required this.downloadService,
    String? Function()? platformProvider,
  }) : _platformProvider = platformProvider ?? currentClientPlatform;

  final ClientDownloadService downloadService;
  final String? Function() _platformProvider;

  Future<ClientUpdate?> check({
    String currentVersion = AppVersion.value,
    String? platform,
  }) async {
    if (!AppVersion.isComparable(currentVersion)) return null;

    final platformKey = platform ?? _platformProvider();
    if (platformKey == null) return null;

    final release = await downloadService.fetchLatestRelease();
    if (!AppVersion.isNewer(
      candidate: release.version,
      current: currentVersion,
    )) {
      return null;
    }

    final isWeb = platformKey == 'web';
    final asset = isWeb ? null : release.asset(platformKey);
    if (!isWeb && asset == null) return null;
    return ClientUpdate(
      currentVersion: currentVersion,
      release: release,
      kind: isWeb ? ClientUpdateKind.web : ClientUpdateKind.desktop,
      asset: asset,
    );
  }
}
