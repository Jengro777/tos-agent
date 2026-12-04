part of '../product_publisher_page.dart';

class _ProductListRail extends StatelessWidget {
  const _ProductListRail({
    required this.products,
    required this.enabled,
    required this.onSelect,
    required this.onAdd,
    required this.onRemove,
  });

  final List<MaterialProductSummary> products;
  final bool enabled;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  Future<void> _confirmRemove(
    BuildContext context,
    int index,
    MaterialProductSummary product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (context) => _RemoveProductDialog(product: product),
    );
    if (confirmed == true) onRemove(index);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('publisher-product-rail'),
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.view_list_rounded,
                size: 15,
                color: AppColors.purple,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr('ui.product_list', '商品列表'),
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.purple50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${products.length}',
                  style: const TextStyle(
                    color: AppColors.purple700,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('ui.manage_materials_5a5cbb', '分别维护每个商品的素材'),
            style: const TextStyle(
              color: AppColors.textFaint,
              fontSize: 9,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              padding: EdgeInsets.zero,
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 7),
              itemBuilder: (context, index) {
                final product = products[index];
                return Material(
                  key: Key('publisher-product-option-$index'),
                  color: product.active ? AppColors.purple50 : AppColors.gray50,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: enabled ? () => onSelect(index) : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: product.active
                              ? const Color(0xFFC4B5FD)
                              : AppColors.gray200,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                product.active
                                    ? Icons.inventory_2_rounded
                                    : Icons.inventory_2_outlined,
                                size: 14,
                                color: product.active
                                    ? AppColors.purple600
                                    : AppColors.textFaint,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  product.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: product.active
                                        ? AppColors.purple700
                                        : AppColors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: product.active
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (product.materialCount > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 16,
                                  ),
                                  height: 16,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: product.active
                                        ? const Color(0xFFDDD6FE)
                                        : AppColors.gray200,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${product.materialCount}',
                                    style: TextStyle(
                                      color: product.active
                                          ? AppColors.purple700
                                          : AppColors.textMuted,
                                      fontSize: 8,
                                      height: 1,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 2),
                              IconButton(
                                key: Key('publisher-product-remove-$index'),
                                onPressed: products.length > 1
                                    ? () => _confirmRemove(
                                        context,
                                        index,
                                        product,
                                      )
                                    : null,
                                tooltip: products.length > 1
                                    ? context.localizeFallback(
                                        '移除 ${product.label}',
                                      )
                                    : context.tr(
                                        'ui.keep_at_least_one',
                                        '至少保留一个商品',
                                      ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 22,
                                  minHeight: 22,
                                ),
                                icon: const Icon(Icons.close_rounded, size: 13),
                                color: AppColors.textFaint,
                                disabledColor: AppColors.gray300,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          _ProductGenerationBadge(
                            status: product.generationStatus,
                            active: product.active,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          AppButton(
            key: const Key('publisher-product-add'),
            label: context.tr('ui.add_product', '新增商品'),
            icon: Icons.add_rounded,
            onPressed: enabled ? onAdd : null,
            variant: AppButtonVariant.outline,
            small: true,
            expand: true,
          ),
        ],
      ),
    );
  }
}

class _ProductGenerationBadge extends StatelessWidget {
  const _ProductGenerationBadge({required this.status, required this.active});

  final MaterialProductGenerationStatus status;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final (sourceLabel, color, background) = switch (status) {
      MaterialProductGenerationStatus.generating => (
        'AI 生成中',
        AppColors.purple700,
        const Color(0xFFF3E8FF),
      ),
      MaterialProductGenerationStatus.generated => (
        '已生成',
        AppColors.green600,
        AppColors.green50,
      ),
      MaterialProductGenerationStatus.failed => (
        '生成失败',
        AppColors.red,
        const Color(0xFFFEF2F2),
      ),
      MaterialProductGenerationStatus.idle => (
        '待生成',
        AppColors.textFaint,
        active ? Colors.white : AppColors.gray100,
      ),
    };
    final label = context.localizeFallback(sourceLabel);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == MaterialProductGenerationStatus.generating)
              SizedBox(
                width: 9,
                height: 9,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: color,
                ),
              )
            else
              Icon(
                switch (status) {
                  MaterialProductGenerationStatus.generated =>
                    Icons.check_circle_rounded,
                  MaterialProductGenerationStatus.failed =>
                    Icons.error_outline_rounded,
                  _ => Icons.schedule_rounded,
                },
                size: 10,
                color: color,
              ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 8,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoveProductDialog extends StatelessWidget {
  const _RemoveProductDialog({required this.product});

  final MaterialProductSummary product;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('remove-product-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppColors.red,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.localizeFallback('确认移除 ${product.label}？'),
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          product.active
                              ? context.tr(
                                  'ui.product_being_bd9ae6',
                                  '该商品正在编辑，移除后将自动切换到其他商品。已添加的素材和未保存内容将无法恢复。',
                                )
                              : context.tr(
                                  'ui.removing_product_84eeb7',
                                  '移除后，该商品已添加的素材和未保存内容将无法恢复。',
                                ),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('remove-product-cancel'),
                    label: context.tr('common.cancel', '取消'),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('remove-product-confirm'),
                    label: context.tr('ui.remove', '确认移除'),
                    icon: Icons.delete_outline_rounded,
                    onPressed: () => Navigator.of(context).pop(true),
                    variant: AppButtonVariant.dangerSoft,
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
