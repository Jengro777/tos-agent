import 'package:material_ui/material_ui.dart';

import '../models/merchant_product.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class DraftBoxPage extends StatelessWidget {
  const DraftBoxPage({
    super.key,
    required this.loadItems,
    required this.refreshRevision,
    this.onEditDraft,
    this.onCreateDraft,
  });

  final Future<List<MerchantProductSummary>> Function() loadItems;
  final int refreshRevision;
  final ValueChanged<MerchantProductSummary>? onEditDraft;
  final VoidCallback? onCreateDraft;

  @override
  Widget build(BuildContext context) {
    return _ProductQueuePage(
      kind: _QueueKind.draft,
      loadItems: loadItems,
      refreshRevision: refreshRevision,
      onEditDraft: onEditDraft,
      onCreateDraft: onCreateDraft,
    );
  }
}

class PendingReviewPage extends StatelessWidget {
  const PendingReviewPage({
    super.key,
    required this.loadItems,
    required this.refreshRevision,
    this.loadReviewDetail,
  });

  final Future<List<MerchantProductSummary>> Function() loadItems;
  final int refreshRevision;
  final Future<String> Function(String id)? loadReviewDetail;

  @override
  Widget build(BuildContext context) {
    return _ProductQueuePage(
      kind: _QueueKind.review,
      loadItems: loadItems,
      refreshRevision: refreshRevision,
      loadReviewDetail: loadReviewDetail,
    );
  }
}

enum _QueueKind { draft, review }

class _ProductQueuePage extends StatefulWidget {
  const _ProductQueuePage({
    required this.kind,
    required this.loadItems,
    required this.refreshRevision,
    this.onEditDraft,
    this.onCreateDraft,
    this.loadReviewDetail,
  });

  final _QueueKind kind;
  final Future<List<MerchantProductSummary>> Function() loadItems;
  final int refreshRevision;
  final ValueChanged<MerchantProductSummary>? onEditDraft;
  final VoidCallback? onCreateDraft;
  final Future<String> Function(String id)? loadReviewDetail;

  @override
  State<_ProductQueuePage> createState() => _ProductQueuePageState();
}

class _ProductQueuePageState extends State<_ProductQueuePage> {
  final TextEditingController _searchController = TextEditingController();
  List<_QueueItem> _items = [];
  String _query = '';
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.refreshRevision > 0) _loadItems();
  }

  @override
  void didUpdateWidget(covariant _ProductQueuePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshRevision != oldWidget.refreshRevision) {
      _loadItems();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summaries = await widget.loadItems();
      if (!mounted) return;
      setState(() {
        _items = summaries.map(_queueItemFromSummary).toList();
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  _QueueItem _queueItemFromSummary(MerchantProductSummary summary) {
    final review = widget.kind == _QueueKind.review;
    return _QueueItem(
      id: summary.id,
      name: summary.title,
      sku: summary.sku,
      category: summary.category,
      timeLabel: review ? '提交时间' : '最后更新',
      time: summary.time,
      value: summary.price,
      icon: review ? Icons.fact_check_outlined : Icons.inventory_2_outlined,
      tint: review ? AppColors.amber50 : AppColors.purple50,
      iconColor: review ? AppColors.amber700 : AppColors.purple600,
      progress: review ? 0.5 : 0.72,
      reviewStage: summary.reviewStage,
      imageUrl: summary.imageUrl,
      source: summary,
    );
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
                        if (_loading) ...[
                          const SizedBox(height: 12),
                          const LinearProgressIndicator(
                            minHeight: 2,
                            color: AppColors.purple,
                            backgroundColor: AppColors.purple50,
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          _QueueErrorBanner(
                            message: _error!,
                            onRetry: _loadItems,
                          ),
                        ],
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
                                  final source = _filteredItems[index].source;
                                  if (source != null) {
                                    widget.onEditDraft!(source);
                                  }
                                  return;
                                }
                                if (widget.loadReviewDetail != null) {
                                  _showReviewDetail(_filteredItems[index].id);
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

  Future<void> _showReviewDetail(String id) async {
    try {
      final message = await widget.loadReviewDetail!(id);
      if (mounted) _showMessage(message);
    } on Object catch (error) {
      if (mounted) _showMessage(error.toString());
    }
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
      onPressed: widget.kind == _QueueKind.review
          ? _loadItems
          : widget.onCreateDraft ??
                () => _showMessage(config.primaryActionMessage),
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
              message,
              style: const TextStyle(
                color: AppColors.red,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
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
