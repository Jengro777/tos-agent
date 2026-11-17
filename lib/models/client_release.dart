class ClientDownloadAsset {
  const ClientDownloadAsset({
    required this.platform,
    required this.name,
    required this.uri,
    required this.size,
  });

  final String platform;
  final String name;
  final Uri uri;
  final int size;
}

class ClientRelease {
  const ClientRelease({
    required this.version,
    required this.tag,
    required this.publishedAt,
    required this.assets,
  });

  final String version;
  final String tag;
  final DateTime? publishedAt;
  final Map<String, ClientDownloadAsset> assets;

  ClientDownloadAsset? asset(String platform) => assets[platform];
}
