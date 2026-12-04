part of '../product_publisher_page.dart';

extension _ProductPublisherMessaging on _ProductPublisherPageState {
  void _showMessage(String message) {
    _dismissMessage();
    if (!mounted) return;
    final run = ++_messageRun;
    final overlay = Overlay.of(context, rootOverlay: true);
    final top = MediaQuery.paddingOf(context).top + 72;
    final isWarning =
        message.contains('失败') ||
        message.contains('错误') ||
        message.contains('请') ||
        message.contains('无法') ||
        message.contains('不支持') ||
        message.contains('HTTP');
    final isSuccess =
        !isWarning &&
        (message.contains('成功') ||
            message.contains('已完成') ||
            message.contains('已保存') ||
            message.contains('已添加') ||
            message.contains('已清除'));
    final background = isWarning
        ? const Color(0xFF9A3412)
        : isSuccess
        ? const Color(0xFF166534)
        : const Color(0xFF4C1D95);
    final accent = isWarning
        ? const Color(0xFFFED7AA)
        : isSuccess
        ? const Color(0xFFBBF7D0)
        : const Color(0xFFDDD6FE);
    final title = isWarning
        ? context.tr('ui.action_needed', '需要处理')
        : isSuccess
        ? context.tr('common.success_42a8', '操作成功')
        : context.tr('common.notice', '操作提示');
    final localizedMessage = context.localizeFallback(message);
    final icon = isWarning
        ? Icons.warning_amber_rounded
        : isSuccess
        ? Icons.check_circle_outline_rounded
        : Icons.info_outline_rounded;
    final entry = OverlayEntry(
      builder: (context) => Positioned(
        top: top,
        left: 16,
        right: 16,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: 1),
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, -10 * (1 - value)),
                  child: child,
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  IgnorePointer(
                    child: Material(
                      key: const Key('publisher-message'),
                      color: background,
                      elevation: 18,
                      shadowColor: Colors.black.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 11, 42, 11),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 20, color: accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    localizedMessage,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton(
                      key: const Key('publisher-message-close'),
                      onPressed: _dismissMessage,
                      tooltip: context.tr('common.close', '关闭'),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    _messageEntry = entry;
    overlay.insert(entry);
    _messageTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && run == _messageRun) _dismissMessage();
    });
  }

  void _dismissMessage() {
    _messageTimer?.cancel();
    _messageTimer = null;
    _messageEntry?.remove();
    _messageEntry = null;
  }

  void _showGenerationError(Object error) {
    _showBlockingMessage(
      title: context.tr('ui.product_generation_failed', '商品生成失败'),
      message: error.toString(),
      dialogKey: const Key('product-generation-error-dialog'),
      closeKey: const Key('product-generation-error-close'),
    );
  }

  void _showBlockingMessage({
    required String title,
    required String message,
    required Key dialogKey,
    required Key closeKey,
  }) {
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.44),
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            key: dialogKey,
            title: Text(title),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                child: SelectableText(dialogContext.localizeFallback(message)),
              ),
            ),
            actions: [
              TextButton(
                key: closeKey,
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(dialogContext.tr('common.close', '关闭')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
