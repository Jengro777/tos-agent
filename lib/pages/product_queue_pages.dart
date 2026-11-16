import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class DraftBoxPage extends StatelessWidget {
  const DraftBoxPage({super.key, this.onEditDraft});

  final ValueChanged<String>? onEditDraft;

  @override
  Widget build(BuildContext context) {
    return _ProductQueuePage(kind: _QueueKind.draft, onEditDraft: onEditDraft);
  }
}

class PendingReviewPage extends StatelessWidget {
  const PendingReviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ProductQueuePage(kind: _QueueKind.review);
  }
}

enum _QueueKind { draft, review }

class _ProductQueuePage extends StatefulWidget {
  const _ProductQueuePage({required this.kind, this.onEditDraft});

  final _QueueKind kind;
  final ValueChanged<String>? onEditDraft;

  @override
  State<_ProductQueuePage> createState() => _ProductQueuePageState();
}

class _ProductQueuePageState extends State<_ProductQueuePage> {
  final TextEditingController _searchController = TextEditingController();
  late final List<_QueueItem> _items = _itemsFor(widget.kind);
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_QueueItem> get _filteredItems {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return _items.where((item) {
      return item.name.toLowerCase().contains(query) ||
          item.sku.toLowerCase().contains(query);
    }).toList();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          width: 300,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final config = _QueueConfig.forKind(widget.kind);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _QueueTopBar(config: config),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeading(config),
                        const SizedBox(height: 24),
                        _buildSummary(config),
                        const SizedBox(height: 24),
                        _buildListHeader(config),
                        const SizedBox(height: 12),
                        if (_filteredItems.isEmpty)
                          _QueueEmptyState(
                            hasSearch: _query.trim().isNotEmpty,
                            config: config,
                          )
                        else
                          for (
                            var index = 0;
                            index < _filteredItems.length;
                            index++
                          ) ...[
                            if (index > 0) const SizedBox(height: 12),
                            _QueueItemCard(
                              key: Key('${config.keyPrefix}-item-$index'),
                              item: _filteredItems[index],
                              config: config,
                              onAction: () {
                                if (widget.onEditDraft != null) {
                                  widget.onEditDraft!(
                                    _filteredItems[index].name,
                                  );
                                  return;
                                }
                                _showMessage(
                                  '${config.itemAction}：${_filteredItems[index].name}',
                                );
                              },
                            ),
                          ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeading(_QueueConfig config) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          config.title,
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 26,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          config.description,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
    final action = AppButton(
      key: Key(config.primaryActionKey),
      label: config.primaryAction,
      icon: config.primaryActionIcon,
      onPressed: () => _showMessage(config.primaryActionMessage),
      variant: AppButtonVariant.primary,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, const SizedBox(height: 18), action],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            action,
          ],
        );
      },
    );
  }

  Widget _buildSummary(_QueueConfig config) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: config.tint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(config.icon, size: 17, color: config.iconColor),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              config.summary,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${_items.length} 件商品',
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListHeader(_QueueConfig config) {
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          config.listTitle,
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${_filteredItems.length}',
          style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
        ),
      ],
    );
    final search = SizedBox(
      width: 280,
      height: 38,
      child: TextField(
        key: Key(config.searchKey),
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        style: const TextStyle(fontSize: 12, color: AppColors.text),
        decoration: InputDecoration(
          hintText: '搜索商品名称或编码',
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 17,
            color: AppColors.textFaint,
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 36),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  tooltip: '清空搜索',
                  icon: const Icon(Icons.close_rounded, size: 15),
                ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: search),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            search,
          ],
        );
      },
    );
  }

  List<_QueueItem> _itemsFor(_QueueKind kind) {
    return switch (kind) {
      _QueueKind.draft => const [
        _QueueItem(
          name: 'SoundMax 无线降噪耳机',
          sku: 'SM-ANC-001',
          category: '消费电子 / 音频设备',
          timeLabel: '最后更新',
          time: '今天 10:24',
          value: '¥399.00',
          icon: Icons.headphones_rounded,
          tint: Color(0xFFF3E8FF),
          iconColor: AppColors.purple600,
          progress: 0.78,
        ),
        _QueueItem(
          name: 'Portable Espresso Maker',
          sku: 'PE-CF-208',
          category: '家居生活 / 咖啡器具',
          timeLabel: '最后更新',
          time: '昨天 18:06',
          value: '¥168.00',
          icon: Icons.coffee_maker_outlined,
          tint: Color(0xFFFFF7ED),
          iconColor: Color(0xFFEA580C),
          progress: 0.46,
        ),
        _QueueItem(
          name: 'Linen Summer Shirt',
          sku: 'LS-SH-031',
          category: '服饰 / 男装',
          timeLabel: '最后更新',
          time: '11 月 14 日',
          value: '¥129.00',
          icon: Icons.checkroom_rounded,
          tint: Color(0xFFEFF6FF),
          iconColor: AppColors.blue,
          progress: 0.92,
        ),
      ],
      _QueueKind.review => const [
        _QueueItem(
          name: 'Smart Fitness Watch S8',
          sku: 'SFW-S8-120',
          category: '消费电子 / 智能穿戴',
          timeLabel: '提交时间',
          time: '今天 09:42',
          value: '¥469.00',
          icon: Icons.watch_outlined,
          tint: Color(0xFFECFDF5),
          iconColor: AppColors.green600,
          progress: 0.65,
          reviewStage: '平台类目审核',
        ),
        _QueueItem(
          name: 'Mini Projector Pro',
          sku: 'MP-PRO-075',
          category: '消费电子 / 影音设备',
          timeLabel: '提交时间',
          time: '昨天 16:18',
          value: '¥899.00',
          icon: Icons.video_camera_back_outlined,
          tint: Color(0xFFF5F3FF),
          iconColor: AppColors.purple600,
          progress: 0.35,
          reviewStage: '资质与合规检查',
        ),
        _QueueItem(
          name: 'Bamboo Desk Organizer',
          sku: 'BD-OR-042',
          category: '办公用品 / 桌面收纳',
          timeLabel: '提交时间',
          time: '11 月 14 日',
          value: '¥79.00',
          icon: Icons.inventory_2_outlined,
          tint: Color(0xFFFFFBEB),
          iconColor: AppColors.amber700,
          progress: 0.82,
          reviewStage: '内容质检',
        ),
      ],
    };
  }
}

class _QueueTopBar extends StatelessWidget {
  const _QueueTopBar({required this.config});

  final _QueueConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Row(
        children: [
          Icon(config.icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 9),
          Text(
            config.title,
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          const _QueueEnvironment(),
        ],
      ),
    );
  }
}

class _QueueEnvironment extends StatelessWidget {
  const _QueueEnvironment();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.sync_rounded, size: 14, color: AppColors.textFaint),
        SizedBox(width: 6),
        Text(
          '数据已同步',
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _QueueItemCard extends StatelessWidget {
  const _QueueItemCard({
    super.key,
    required this.item,
    required this.config,
    required this.onAction,
  });

  final _QueueItem item;
  final _QueueConfig config;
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
                  _QueueMeta(label: '商品价格', value: item.value),
                  if (item.reviewStage != null)
                    _QueueMeta(label: '当前环节', value: item.reviewStage!),
                ],
              );
              final progress = SizedBox(
                width: constraints.maxWidth < 620 ? double.infinity : 220,
                child: Row(
                  children: [
                    Text(
                      config.progressLabel,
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
              label: config.itemAction,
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
          label,
          style: const TextStyle(color: AppColors.textFaint, fontSize: 10),
        ),
        const SizedBox(width: 6),
        Text(
          value,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}

class _QueueStatusBadge extends StatelessWidget {
  const _QueueStatusBadge({required this.config});

  final _QueueConfig config;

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
        config.statusLabel,
        style: TextStyle(
          color: config.statusColor,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _QueueEmptyState extends StatelessWidget {
  const _QueueEmptyState({required this.hasSearch, required this.config});

  final bool hasSearch;
  final _QueueConfig config;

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
            hasSearch ? '没有找到匹配的商品' : '暂无商品',
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            hasSearch ? '请尝试其他商品名称或编码' : config.emptyDescription,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _QueueConfig {
  const _QueueConfig({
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

  final _QueueKind kind;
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

  String get keyPrefix => kind == _QueueKind.draft ? 'draft' : 'review';

  static _QueueConfig forKind(_QueueKind kind) {
    return switch (kind) {
      _QueueKind.draft => const _QueueConfig(
        kind: _QueueKind.draft,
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
        itemAction: '继续编辑',
        itemActionIcon: Icons.edit_outlined,
        progressLabel: '完成度',
        progressColor: AppColors.purple600,
        statusLabel: '草稿',
        statusTint: AppColors.gray50,
        statusBorder: AppColors.gray200,
        statusColor: AppColors.textMuted,
        emptyDescription: '新建商品草稿后会显示在这里。',
      ),
      _QueueKind.review => const _QueueConfig(
        kind: _QueueKind.review,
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
  });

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
}
