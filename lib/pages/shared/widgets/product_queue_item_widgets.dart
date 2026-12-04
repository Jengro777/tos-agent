part of '../product_queue_page.dart';

class _QueueItemCard extends StatelessWidget {
  const _QueueItemCard({
    super.key,
    required this.item,
    required this.config,
    required this.onAction,
  });

  final _QueueItem item;
  final ProductQueueConfig config;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, size: 22, color: item.iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.category}  ·  ${item.sku}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _QueueStatusBadge(config: config),
            ],
          ),
          const SizedBox(height: 15),
          const AppDivider(color: AppColors.gray100),
          const SizedBox(height: 13),
          LayoutBuilder(
            builder: (context, constraints) {
              final metadata = Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  _QueueMeta(label: item.timeLabel, value: item.time),
                  _QueueMeta(
                    label: context.tr('ui.product_price', '商品价格'),
                    value: item.value,
                  ),
                  if (item.reviewStage != null)
                    _QueueMeta(
                      label: context.tr('ui.stage', '当前环节'),
                      value: item.reviewStage!,
                    ),
                ],
              );
              final progress = SizedBox(
                width: constraints.maxWidth < 620 ? double.infinity : 220,
                child: Row(
                  children: [
                    Text(
                      context.localizeFallback(config.progressLabel),
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: item.progress,
                          minHeight: 5,
                          backgroundColor: AppColors.gray100,
                          color: config.progressColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(item.progress * 100).round()}%',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              );
              if (constraints.maxWidth < 620) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [metadata, const SizedBox(height: 13), progress],
                );
              }
              return Row(
                children: [
                  Expanded(child: metadata),
                  const SizedBox(width: 20),
                  progress,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: context.localizeFallback(config.itemAction),
              icon: config.itemActionIcon,
              onPressed: onAction,
              variant: AppButtonVariant.outline,
              small: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueMeta extends StatelessWidget {
  const _QueueMeta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.localizeFallback(label),
          style: const TextStyle(color: AppColors.textFaint, fontSize: 10),
        ),
        const SizedBox(width: 6),
        Text(
          context.localizeFallback(value),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}

class _QueueStatusBadge extends StatelessWidget {
  const _QueueStatusBadge({required this.config});

  final ProductQueueConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: config.statusTint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: config.statusBorder),
      ),
      child: Text(
        context.localizeFallback(config.statusLabel),
        style: TextStyle(
          color: config.statusColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _QueueErrorBanner extends StatelessWidget {
  const _QueueErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('queue-error-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 16,
            color: AppColors.red,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.localizeFallback(message),
              style: const TextStyle(
                color: AppColors.red,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(context.tr('common.retry', '重试')),
          ),
        ],
      ),
    );
  }
}

class _QueueEmptyState extends StatelessWidget {
  const _QueueEmptyState({required this.hasSearch, required this.config});

  final bool hasSearch;
  final ProductQueueConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Column(
        children: [
          Icon(
            hasSearch ? Icons.search_off_rounded : config.icon,
            size: 32,
            color: AppColors.textFaint,
          ),
          const SizedBox(height: 12),
          Text(
            hasSearch
                ? context.tr('ui.no_matching_products', '没有找到匹配的商品')
                : context.tr('ui.no_products', '暂无商品'),
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            hasSearch
                ? context.tr('ui.try_another_product_name', '请尝试其他商品名称或编码')
                : context.localizeFallback(config.emptyDescription),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
