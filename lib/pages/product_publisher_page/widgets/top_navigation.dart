part of '../product_publisher_page.dart';

class _TopNavigation extends StatelessWidget {
  const _TopNavigation({
    required this.title,
    required this.subtitle,
    required this.modelOptions,
    required this.modelsLoading,
    required this.modelsError,
    required this.defaultModel,
    required this.onRefreshModels,
    required this.onDefaultModelChanged,
    required this.isDraft,
    required this.isAnalysisComplete,
    required this.canPublish,
    required this.onPublish,
    required this.activeStore,
    required this.onOpenStoreSwitcher,
    this.onBack,
    this.onOpenChat,
  });

  final String title;
  final String subtitle;
  final List<_PublisherModelOption> modelOptions;
  final bool modelsLoading;
  final String? modelsError;
  final String defaultModel;
  final Future<List<_PublisherModelOption>> Function() onRefreshModels;
  final ValueChanged<String> onDefaultModelChanged;
  final bool isDraft;
  final bool isAnalysisComplete;
  final bool canPublish;
  final VoidCallback onPublish;
  final SellerSession? activeStore;
  final VoidCallback? onOpenStoreSwitcher;
  final VoidCallback? onBack;
  final VoidCallback? onOpenChat;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 760;
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            if (onBack == null)
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.purple600,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.smart_toy_outlined,
                  size: 17,
                  color: Colors.white,
                ),
              )
            else
              IconButton(
                key: const Key('draft-editor-back'),
                onPressed: onBack,
                tooltip: context.tr('workspace.back_to_drafts', '返回草稿箱'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.gray800,
                            fontSize: 17,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 10,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  _DefaultModelSelector(
                    width: width,
                    options: modelOptions,
                    loading: modelsLoading,
                    error: modelsError,
                    value: defaultModel,
                    onRefresh: onRefreshModels,
                    onChanged: onDefaultModelChanged,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            if (width < 900 && onOpenStoreSwitcher != null) ...[
              IconButton(
                key: const Key('compact-store-switcher'),
                onPressed: onOpenStoreSwitcher,
                tooltip: activeStore == null
                    ? context.tr('ui.sign_store_7325', '登录店铺')
                    : context.l10n.isEnglish
                    ? 'Current store: ${activeStore!.displayName}'
                    : '当前店铺：${activeStore!.displayName}',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  activeStore == null
                      ? Icons.storefront_outlined
                      : Icons.storefront_rounded,
                  size: 19,
                  color: activeStore == null
                      ? AppColors.textFaint
                      : AppColors.purple600,
                ),
              ),
              const SizedBox(width: 5),
            ],
            if (onOpenChat != null) ...[
              AppButton(
                key: const Key('ai-chat-open'),
                label: width < 520
                    ? 'AI'
                    : context.tr('workspace.ai_chat', 'AI 对话'),
                icon: Icons.forum_outlined,
                onPressed: onOpenChat,
                small: compact,
              ),
              const SizedBox(width: 8),
            ],
            if (isDraft) ...[
              const SizedBox(width: 12),
              AppButton(
                key: const Key('publisher-publish'),
                label: canPublish
                    ? context.tr('workspace.submit_review', '提交审核')
                    : context.tr('workspace.loading_draft', '加载草稿中'),
                icon: canPublish
                    ? Icons.check_circle_outline
                    : Icons.lock_outline,
                onPressed: canPublish ? onPublish : null,
                variant: AppButtonVariant.primary,
                small: compact,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DefaultModelSelector extends StatelessWidget {
  const _DefaultModelSelector({
    required this.width,
    required this.options,
    required this.loading,
    required this.error,
    required this.value,
    required this.onRefresh,
    required this.onChanged,
  });

  final double width;
  final List<_PublisherModelOption> options;
  final bool loading;
  final String? error;
  final String value;
  final Future<List<_PublisherModelOption>> Function() onRefresh;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      final statusLabel = loading
          ? '模型加载中...'
          : error == null
          ? '暂无可用模型'
          : '模型加载失败';
      final localizedStatus = context.localizeFallback(statusLabel);
      final label = loading
          ? localizedStatus
          : context.l10n.isEnglish
          ? '$localizedStatus. Click to retry.'
          : '$statusLabel，点击重试';
      final retry = loading ? null : () => unawaited(onRefresh());
      if (width < 760) {
        return Semantics(
          button: retry != null,
          label: retry == null
              ? localizedStatus
              : context.tr('ui.reload_models', '重新加载模型'),
          child: Tooltip(
            message: error ?? label,
            child: InkWell(
              key: retry == null ? null : const Key('publisher-model-retry'),
              onTap: retry,
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 28,
                height: 28,
                child: Center(
                  child: loading
                      ? const SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 1.6),
                        )
                      : const Icon(
                          Icons.cloud_off_outlined,
                          size: 16,
                          color: AppColors.textFaint,
                        ),
                ),
              ),
            ),
          ),
        );
      }
      return Semantics(
        button: retry != null,
        label: retry == null
            ? localizedStatus
            : context.tr('ui.reload_models', '重新加载模型'),
        child: Tooltip(
          message: error ?? label,
          child: InkWell(
            key: retry == null ? null : const Key('publisher-model-retry'),
            onTap: retry,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (loading)
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.6),
                    )
                  else
                    const Icon(
                      Icons.cloud_off_outlined,
                      size: 15,
                      color: AppColors.textFaint,
                    ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (width >= 1300) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr('ui.default_model', '默认模型'),
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 190,
            child: _ModelPickerTrigger(
              options: options,
              value: value,
              onRefresh: onRefresh,
              onChanged: onChanged,
            ),
          ),
        ],
      );
    }
    if (width >= 760) {
      return SizedBox(
        width: 180,
        child: _ModelPickerTrigger(
          options: options,
          value: value,
          onRefresh: onRefresh,
          onChanged: onChanged,
        ),
      );
    }
    return Builder(
      builder: (buttonContext) => IconButton(
        key: const Key('publisher-default-model-select'),
        tooltip: context.tr('ui.select_default_model', '选择默认模型'),
        onPressed: () => _openPublisherModelPicker(
          buttonContext,
          options: options,
          value: value,
          onRefresh: onRefresh,
          onChanged: onChanged,
        ),
        icon: const Icon(
          Icons.memory_outlined,
          size: 19,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _ModelPickerTrigger extends StatelessWidget {
  const _ModelPickerTrigger({
    required this.options,
    required this.value,
    required this.onRefresh,
    required this.onChanged,
  });

  final List<_PublisherModelOption> options;
  final String value;
  final Future<List<_PublisherModelOption>> Function() onRefresh;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = options.firstWhere(
      (option) => option.model == value,
      orElse: () => options.first,
    );
    return Tooltip(
      message:
          '${context.localizeFallback(selected.provider)} · '
          '${context.localizeFallback(selected.credential)}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('publisher-default-model-select'),
          onTap: () => _openPublisherModelPicker(
            context,
            options: options,
            value: value,
            onRefresh: onRefresh,
            onChanged: onChanged,
          ),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 12,
                  color: AppColors.green600,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    selected.model,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppColors.textFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _formatCharacterCount(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

Future<void> _openPublisherModelPicker(
  BuildContext context, {
  required List<_PublisherModelOption> options,
  required String value,
  required Future<List<_PublisherModelOption>> Function() onRefresh,
  required ValueChanged<String> onChanged,
}) async {
  final screenSize = MediaQuery.sizeOf(context);
  final anchorBox = context.findRenderObject();
  final anchorRect = anchorBox is RenderBox && anchorBox.hasSize
      ? anchorBox.localToGlobal(Offset.zero) & anchorBox.size
      : Rect.fromLTWH(screenSize.width - 208, 56, 190, 32);
  final width = (screenSize.width - 32).clamp(280.0, 560.0).toDouble();
  final maxLeft = math.max(8.0, screenSize.width - width - 8);
  final left = (anchorRect.right - width).clamp(8.0, maxLeft).toDouble();
  final top = anchorRect.bottom + 8;
  final availableHeight = screenSize.height - top - 16;
  final height = math.min(620.0, math.max(260.0, availableHeight));
  final selected = await showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.tr('ui.close_model_picker', '关闭模型选择'),
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 140),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.025),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (context, animation, secondaryAnimation) => Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          child: _PublisherModelPickerPopover(
            width: width,
            height: height,
            options: options,
            initialValue: value,
            onRefresh: onRefresh,
          ),
        ),
      ],
    ),
  );
  if (selected != null) onChanged(selected);
}
