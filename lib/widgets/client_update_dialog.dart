import 'package:material_ui/material_ui.dart';

import '../services/platform/client_download_service.dart';
import '../services/platform/client_update_service.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class ClientUpdateDialog extends StatefulWidget {
  const ClientUpdateDialog({
    super.key,
    required this.service,
    required this.update,
    required this.refreshPage,
  });

  final ClientDownloadService service;
  final ClientUpdate update;
  final Future<void> Function() refreshPage;

  static Future<void> show(
    BuildContext context, {
    required ClientDownloadService service,
    required ClientUpdate update,
    required Future<void> Function() refreshPage,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => ClientUpdateDialog(
        service: service,
        update: update,
        refreshPage: refreshPage,
      ),
    );
  }

  @override
  State<ClientUpdateDialog> createState() => _ClientUpdateDialogState();
}

class _ClientUpdateDialogState extends State<ClientUpdateDialog> {
  bool _actionInProgress = false;
  String? _errorMessage;
  bool _actionCompleted = false;

  Future<void> _performUpdate() async {
    if (_actionInProgress) return;
    setState(() {
      _actionInProgress = true;
      _errorMessage = null;
    });
    try {
      if (widget.update.isWeb) {
        await widget.refreshPage();
      } else {
        await widget.service.openDownload(widget.update.asset!);
      }
      if (!mounted) return;
      setState(() {
        _actionInProgress = false;
        _actionCompleted = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _actionInProgress = false;
        _errorMessage = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    final release = update.release;
    final isWeb = update.isWeb;

    return Dialog(
      key: const Key('client-update-dialog'),
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.purple50,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.system_update_alt_rounded,
                      color: AppColors.purple600,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('ui.update_available', '发现新版本'),
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isWeb
                              ? context.l10n.isEnglish
                                    ? 'Tospino Agent ${release.tag} is ready'
                                    : 'Tospino Agent ${release.tag} 已可更新'
                              : context.l10n.isEnglish
                              ? 'Tospino Agent ${release.tag} is available'
                              : 'Tospino Agent ${release.tag} 已可下载',
                          key: const Key('client-update-version'),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('ui.update_later', '稍后更新'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 19),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: AppColors.gray50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.gray200),
                ),
                child: Row(
                  children: [
                    _VersionLabel(
                      label: context.tr('ui.version', '当前版本'),
                      value: 'v${update.currentVersion}',
                      strikeThrough: true,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: AppColors.textFaint,
                      ),
                    ),
                    _VersionLabel(
                      label: context.tr('ui.latest_version', '最新版本'),
                      value: release.tag,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _actionCompleted
                    ? isWeb
                          ? context.tr(
                              'ui.page_refresh_was_requested',
                              '页面已请求刷新。若浏览器没有自动刷新，请手动重新加载当前页面。',
                            )
                          : context.tr(
                              'ui.download_page_open_restart',
                              '下载页面已打开，完成安装后重新启动应用即可使用新版本。',
                            )
                    : isWeb
                    ? context.tr(
                        'ui.latest_web_version_will',
                        '刷新后会加载最新网页版本，当前页面中尚未保存的内容可能会丢失。',
                      )
                    : context.tr(
                        'ui.complete_installer_eec004',
                        '为你准备的是当前设备对应的完整安装包，安装前不会影响正在使用的版本。',
                      ),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10,
                  height: 1.55,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  key: const Key('client-update-error'),
                  style: const TextStyle(color: AppColors.red, fontSize: 10),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const Key('client-update-later'),
                    onPressed: _actionInProgress
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(
                      _actionCompleted
                          ? context.tr('common.close', '关闭')
                          : context.tr('ui.remind_me_later', '稍后提醒'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: Key(
                      isWeb
                          ? 'client-update-refresh'
                          : 'client-update-download',
                    ),
                    onPressed: _actionInProgress || _actionCompleted
                        ? null
                        : _performUpdate,
                    icon: _actionInProgress
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            isWeb
                                ? Icons.refresh_rounded
                                : Icons.download_rounded,
                            size: 17,
                          ),
                    label: Text(
                      _actionCompleted
                          ? isWeb
                                ? context.tr('ui.page_refreshed', '页面已刷新')
                                : context.tr('ui.download_opened', '已打开下载')
                          : isWeb
                          ? context.tr('ui.refresh_page', '刷新页面')
                          : context.tr('ui.update_now', '立即更新'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionLabel extends StatelessWidget {
  const _VersionLabel({
    required this.label,
    required this.value,
    this.strikeThrough = false,
  });

  final String label;
  final String value;
  final bool strikeThrough;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.localizeFallback(label),
            style: const TextStyle(color: AppColors.textFaint, fontSize: 9),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              color: strikeThrough ? AppColors.textFaint : AppColors.textStrong,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              decoration: strikeThrough ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
