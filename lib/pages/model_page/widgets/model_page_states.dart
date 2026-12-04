part of '../model_page.dart';

class _ModelCatalogState extends StatelessWidget {
  const _ModelCatalogState({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Column(
        children: [
          if (loading)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(
              Icons.cloud_off_outlined,
              color: AppColors.textFaint,
              size: 24,
            ),
          const SizedBox(height: 12),
          Text(
            context.localizeFallback(message),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            AppButton(
              label: context.tr('ui.try_again', '重新获取'),
              onPressed: onRetry,
              variant: AppButtonVariant.secondary,
              small: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _UnavailableProviderCard extends StatelessWidget {
  const _UnavailableProviderCard({
    super.key,
    required this.provider,
    required this.state,
    required this.isRefreshing,
    required this.onRefresh,
  });

  final String provider;
  final AiModelCatalogProvider state;
  final bool isRefreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final providerLabel = switch (provider) {
      'openai' => 'OpenAI',
      'qwen' => '千问',
      'deepseek' => 'DeepSeek',
      'zhipu' => '智谱',
      'gemini' => 'Gemini',
      _ => provider,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.gray100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              switch (provider) {
                'openai' => Icons.blur_circular_rounded,
                'qwen' => Icons.auto_awesome_rounded,
                'gemini' => Icons.auto_awesome_rounded,
                _ => Icons.psychology_alt_outlined,
              },
              size: 18,
              color: AppColors.textFaint,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.isEnglish
                            ? '$providerLabel model catalog unavailable'
                            : '$providerLabel 模型目录不可用',
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const _ConnectedBadge(managed: true),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  context.localizeFallback(
                    state.message?.trim().isNotEmpty == true
                        ? state.message!.trim()
                        : '供应商没有返回可用于文本生成的模型',
                  ),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
                if (state.source.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${context.tr('ui.endpoint', '查询路径')}${state.source}',
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 16),
          AppButton(
            key: Key('refresh-unavailable-model-provider-$provider'),
            label: isRefreshing
                ? context.tr('ui.fetching', '获取中...')
                : context.tr('ui.try_again', '重新获取'),
            icon: isRefreshing ? null : Icons.refresh_rounded,
            onPressed: isRefreshing ? null : onRefresh,
            variant: AppButtonVariant.secondary,
            small: true,
            trailing: isRefreshing
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.6,
                      color: AppColors.textFaint,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _EmptyModelState extends StatelessWidget {
  const _EmptyModelState({required this.onAddModel});

  final VoidCallback onAddModel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 42),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: AppColors.gray100,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.memory_outlined,
              color: AppColors.textFaint,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('ui.no_models_connected', '还没有连接模型'),
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            context.tr(
              'ui.add_openai_compatible_model',
              '添加一个兼容 OpenAI 协议的模型即可开始使用。',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          AppButton(
            label: context.tr('ui.add_model', '添加模型'),
            icon: Icons.add_rounded,
            onPressed: onAddModel,
            variant: AppButtonVariant.primary,
          ),
        ],
      ),
    );
  }
}
