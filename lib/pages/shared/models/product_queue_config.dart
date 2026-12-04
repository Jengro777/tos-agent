part of '../product_queue_page.dart';

class ProductQueueConfig {
  const ProductQueueConfig({
    required this.kind,
    required this.title,
    required this.description,
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.summary,
    required this.listTitle,
    required this.searchKey,
    required this.primaryActionKey,
    required this.primaryAction,
    required this.primaryActionIcon,
    required this.primaryActionMessage,
    required this.itemAction,
    required this.itemActionIcon,
    required this.progressLabel,
    required this.progressColor,
    required this.statusLabel,
    required this.statusTint,
    required this.statusBorder,
    required this.statusColor,
    required this.emptyDescription,
  });

  final ProductQueueKind kind;
  final String title;
  final String description;
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String summary;
  final String listTitle;
  final String searchKey;
  final String primaryActionKey;
  final String primaryAction;
  final IconData primaryActionIcon;
  final String primaryActionMessage;
  final String itemAction;
  final IconData itemActionIcon;
  final String progressLabel;
  final Color progressColor;
  final String statusLabel;
  final Color statusTint;
  final Color statusBorder;
  final Color statusColor;
  final String emptyDescription;

  String get keyPrefix => kind == ProductQueueKind.draft ? 'draft' : 'review';

  static ProductQueueConfig forKind(ProductQueueKind kind) {
    return switch (kind) {
      ProductQueueKind.draft => const ProductQueueConfig(
        kind: ProductQueueKind.draft,
        title: '草稿箱',
        description: '继续完善尚未提交的商品，填写完成后即可提交审核。',
        icon: Icons.drafts_outlined,
        tint: AppColors.purple50,
        iconColor: AppColors.purple600,
        summary: '草稿会自动保留当前编辑进度，发布前仍可继续修改商品资料。',
        listTitle: '全部草稿',
        searchKey: 'draft-search',
        primaryActionKey: 'draft-create',
        primaryAction: '新建草稿',
        primaryActionIcon: Icons.add_rounded,
        primaryActionMessage: '新建草稿入口已打开',
        itemAction: '编辑并发布',
        itemActionIcon: Icons.publish_outlined,
        progressLabel: '完成度',
        progressColor: AppColors.purple600,
        statusLabel: '草稿',
        statusTint: AppColors.gray50,
        statusBorder: AppColors.gray200,
        statusColor: AppColors.textMuted,
        emptyDescription: '新建商品草稿后会显示在这里。',
      ),
      ProductQueueKind.review => const ProductQueueConfig(
        kind: ProductQueueKind.review,
        title: '等待审核',
        description: '跟踪已提交商品的审核进度，审核完成前仍可查看当前环节。',
        icon: Icons.pending_actions_outlined,
        tint: AppColors.amber50,
        iconColor: AppColors.amber700,
        summary: '平台正在检查商品资料与合规信息，审核结果更新后会自动同步。',
        listTitle: '审核队列',
        searchKey: 'review-search',
        primaryActionKey: 'review-refresh',
        primaryAction: '刷新进度',
        primaryActionIcon: Icons.refresh_rounded,
        primaryActionMessage: '审核进度已刷新',
        itemAction: '查看进度',
        itemActionIcon: Icons.timeline_rounded,
        progressLabel: '审核进度',
        progressColor: AppColors.amber,
        statusLabel: '等待审核',
        statusTint: AppColors.amber50,
        statusBorder: AppColors.amber200,
        statusColor: AppColors.amber700,
        emptyDescription: '提交商品审核后会显示在这里。',
      ),
    };
  }
}

class _QueueItem {
  const _QueueItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.category,
    required this.timeLabel,
    required this.time,
    required this.value,
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.progress,
    this.reviewStage,
    this.imageUrl = '',
    this.source,
  });

  final String id;
  final String name;
  final String sku;
  final String category;
  final String timeLabel;
  final String time;
  final String value;
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final double progress;
  final String? reviewStage;
  final String imageUrl;
  final MerchantProductSummary? source;
}
