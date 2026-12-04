import 'package:material_ui/material_ui.dart';

import '../models/client_release.dart';
import '../l10n/app_localizations.dart';
import '../services/platform/client_download_service.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class ClientDownloadDialog extends StatefulWidget {
  const ClientDownloadDialog({super.key, required this.service});

  final ClientDownloadService service;

  static Future<void> show(
    BuildContext context, {
    required ClientDownloadService service,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ClientDownloadDialog(service: service),
    );
  }

  @override
  State<ClientDownloadDialog> createState() => _ClientDownloadDialogState();
}

class _ClientDownloadDialogState extends State<ClientDownloadDialog> {
  late Future<ClientRelease> _releaseFuture;
  String? _openingPlatform;
  String? _actionMessage;

  static const _platforms = [
    _ClientPlatform(
      key: 'windows',
      label: 'Windows x64',
      detail: '适用于 Windows 10 / 11 安装程序',
      icon: Icons.desktop_windows_outlined,
    ),
    _ClientPlatform(
      key: 'macos-arm64',
      label: 'macOS Apple Silicon',
      detail: '适用于 M1、M2、M3 及后续芯片',
      icon: Icons.laptop_mac_outlined,
    ),
    _ClientPlatform(
      key: 'macos-amd64',
      label: 'macOS Intel',
      detail: '适用于 Intel 芯片的 Mac',
      icon: Icons.laptop_mac_outlined,
    ),
    _ClientPlatform(
      key: 'linux',
      label: 'Linux x64',
      detail: 'Debian / Ubuntu / Deepin 安装包',
      icon: Icons.computer_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _releaseFuture = widget.service.fetchLatestRelease();
  }

  void _retry() {
    setState(() {
      _actionMessage = null;
      _releaseFuture = widget.service.fetchLatestRelease();
    });
  }

  Future<void> _download(ClientDownloadAsset asset) async {
    if (_openingPlatform != null) return;
    setState(() {
      _openingPlatform = asset.platform;
      _actionMessage = null;
    });
    try {
      await widget.service.openDownload(asset);
      if (!mounted) return;
      setState(() {
        _openingPlatform = null;
        _actionMessage = '已打开下载链接';
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _openingPlatform = null;
        _actionMessage = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: FutureBuilder<ClientRelease>(
          future: _releaseFuture,
          builder: (context, snapshot) {
            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.purple50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.download_rounded,
                            color: AppColors.purple600,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  'common.download_desktop',
                                  '下载桌面客户端',
                                ),
                                style: const TextStyle(
                                  color: AppColors.textStrong,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                context.tr(
                                  'ui.choose_installer_device',
                                  '选择当前设备对应的安装包',
                                ),
                                style: const TextStyle(
                                  color: AppColors.textFaint,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.tr('common.close', '关闭'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (snapshot.connectionState != ConnectionState.done)
                      const _DownloadLoading()
                    else if (snapshot.hasError)
                      _DownloadError(
                        message: snapshot.error.toString(),
                        onRetry: _retry,
                      )
                    else
                      _buildRelease(snapshot.requireData),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRelease(ClientRelease release) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.green50,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                size: 16,
                color: AppColors.green600,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.isEnglish
                      ? 'Latest complete release ${release.tag}'
                      : '最新完整版本 ${release.tag}',
                  key: const Key('client-download-release'),
                  style: const TextStyle(
                    color: AppColors.green600,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.tr(
            'ui.previous_complete_74d991',
            '新版本打包期间会继续提供上一个完整版本，不会出现下载到半成品的情况。',
          ),
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        for (final platform in _platforms)
          if (release.asset(platform.key) case final asset?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _DownloadAssetTile(
                platform: platform,
                asset: asset,
                opening: _openingPlatform == platform.key,
                disabled: _openingPlatform != null,
                onDownload: () => _download(asset),
              ),
            ),
        if (_actionMessage != null) ...[
          const SizedBox(height: 4),
          Text(
            context.localizeFallback(_actionMessage!),
            key: const Key('client-download-status'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _actionMessage == '已打开下载链接'
                  ? AppColors.green600
                  : AppColors.red,
              fontSize: 10,
            ),
          ),
        ],
      ],
    );
  }
}

class _DownloadLoading extends StatelessWidget {
  const _DownloadLoading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 38),
      child: Column(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('ui.fetching_latest_9331c0', '正在获取最新完整版本...'),
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _DownloadError extends StatelessWidget {
  const _DownloadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.red, size: 24),
          const SizedBox(height: 9),
          Text(
            context.localizeFallback(message),
            key: const Key('client-download-error'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.red,
              fontSize: 11,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            key: const Key('client-download-retry'),
            label: context.tr('ui.try_again', '重新获取'),
            onPressed: onRetry,
            icon: Icons.refresh_rounded,
          ),
        ],
      ),
    );
  }
}

class _DownloadAssetTile extends StatelessWidget {
  const _DownloadAssetTile({
    required this.platform,
    required this.asset,
    required this.opening,
    required this.disabled,
    required this.onDownload,
  });

  final _ClientPlatform platform;
  final ClientDownloadAsset asset;
  final bool opening;
  final bool disabled;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.gray200),
            ),
            child: Icon(platform.icon, size: 17, color: AppColors.textMuted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  platform.label,
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${context.localizeFallback(platform.detail)} · ${_formatSize(asset.size)}',
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 34,
            child: AppButton(
              key: Key('client-download-${platform.key}'),
              label: opening
                  ? context.tr('ui.opening', '正在打开')
                  : context.tr('common.download', '下载'),
              icon: opening ? null : Icons.download_rounded,
              onPressed: disabled ? null : onDownload,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatSize(int bytes) {
    if (bytes <= 0) return '大小未知';
    final megabytes = bytes / (1024 * 1024);
    return '${megabytes.toStringAsFixed(megabytes >= 100 ? 0 : 1)} MB';
  }
}

class _ClientPlatform {
  const _ClientPlatform({
    required this.key,
    required this.label,
    required this.detail,
    required this.icon,
  });

  final String key;
  final String label;
  final String detail;
  final IconData icon;
}
