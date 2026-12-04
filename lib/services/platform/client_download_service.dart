import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../models/client_release.dart';

class ClientDownloadException implements Exception {
  const ClientDownloadException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ClientDownloadService {
  ClientDownloadService({
    http.Client? client,
    Uri? latestEndpoint,
    Future<bool> Function(Uri uri)? openUri,
  }) : _client = client ?? http.Client(),
       _latestEndpoint = latestEndpoint ?? _defaultLatestEndpoint(),
       _openUri = openUri ?? _launchExternal;

  final http.Client _client;
  final Uri? _latestEndpoint;
  final Future<bool> Function(Uri uri) _openUri;
  bool _closed = false;

  Future<ClientRelease> fetchLatestRelease() async {
    final endpoint = _latestEndpoint;
    if (endpoint == null) {
      throw const ClientDownloadException('当前安装包尚未配置客户端下载服务，请从网页端下载最新版本。');
    }

    final http.Response response;
    try {
      response = await _client
          .get(endpoint, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
    } on Object catch (error) {
      throw ClientDownloadException('获取最新客户端版本失败：$error');
    }

    Map<String, dynamic> payload;
    try {
      payload = jsonDecode(response.body) as Map<String, dynamic>;
    } on Object {
      throw ClientDownloadException(
        '客户端下载服务返回了无法识别的数据（HTTP ${response.statusCode}）',
      );
    }

    if (response.statusCode != 200) {
      throw ClientDownloadException(
        payload['error'] as String? ??
            '获取最新客户端版本失败（HTTP ${response.statusCode}）',
      );
    }

    final tag = payload['tag'] as String? ?? '';
    final rawAssets = payload['assets'];
    if (tag.isEmpty || rawAssets is! Map<String, dynamic>) {
      throw const ClientDownloadException('客户端下载数据缺少版本或安装包信息');
    }

    final assets = <String, ClientDownloadAsset>{};
    for (final entry in rawAssets.entries) {
      final value = entry.value;
      if (value is! Map<String, dynamic>) continue;
      final name = value['name'] as String? ?? '';
      final rawUrl = value['downloadUrl'] as String? ?? '';
      if (name.isEmpty || rawUrl.isEmpty) continue;
      final parsedUri = Uri.parse(rawUrl);
      final uri = parsedUri.hasScheme
          ? parsedUri
          : endpoint.resolveUri(parsedUri);
      assets[entry.key] = ClientDownloadAsset(
        platform: entry.key,
        name: name,
        uri: uri,
        size: (value['size'] as num?)?.toInt() ?? 0,
      );
    }

    if (assets.isEmpty) {
      throw const ClientDownloadException('最新完整版本中没有可下载的客户端安装包');
    }

    return ClientRelease(
      version: payload['version'] as String? ?? tag.replaceFirst('v', ''),
      tag: tag,
      publishedAt: DateTime.tryParse(payload['publishedAt'] as String? ?? ''),
      assets: assets,
    );
  }

  Future<void> openDownload(ClientDownloadAsset asset) async {
    final opened = await _openUri(asset.uri);
    if (!opened) {
      throw const ClientDownloadException('无法打开下载链接，请稍后重试');
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _client.close();
  }

  static Uri? _defaultLatestEndpoint() {
    const configured = String.fromEnvironment('CLIENT_DOWNLOAD_ENDPOINT');
    if (configured.trim().isNotEmpty) {
      return Uri.tryParse(configured.trim());
    }
    if (kIsWeb) {
      return Uri.base.resolve('/api/client-download/latest');
    }
    return Uri.parse('https://tos-agent.pages.dev/api/client-download/latest');
  }

  static Future<bool> _launchExternal(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
