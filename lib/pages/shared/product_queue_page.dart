import 'package:material_ui/material_ui.dart';

import '../../models/merchant_product.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

part 'models/product_queue_config.dart';
part 'widgets/product_queue_item_widgets.dart';
part 'widgets/product_queue_top_bar.dart';

enum ProductQueueKind { draft, review }

class ProductQueuePage extends StatefulWidget {
  const ProductQueuePage({
    super.key,
    required this.kind,
    required this.loadItems,
    required this.refreshRevision,
    this.onEditDraft,
    this.onCreateDraft,
    this.loadReviewDetail,
  });

  final ProductQueueKind kind;
  final Future<List<MerchantProductSummary>> Function() loadItems;
  final int refreshRevision;
  final ValueChanged<MerchantProductSummary>? onEditDraft;
  final VoidCallback? onCreateDraft;
  final Future<String> Function(String id)? loadReviewDetail;

  @override
  State<ProductQueuePage> createState() => _ProductQueuePageState();
}

class _ProductQueuePageState extends State<ProductQueuePage> {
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
  void didUpdateWidget(covariant ProductQueuePage oldWidget) {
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
    final review = widget.kind == ProductQueueKind.review;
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
          content: Text(context.localizeFallback(message)),
          behavior: SnackBarBehavior.floating,
          width: 300,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final config = ProductQueueConfig.forKind(widget.kind);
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

  Widget _buildHeading(ProductQueueConfig config) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.localizeFallback(config.title),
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
          context.localizeFallback(config.description),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
    final action = AppButton(
      key: Key(config.primaryActionKey),
      label: context.localizeFallback(config.primaryAction),
      icon: config.primaryActionIcon,
      onPressed: widget.kind == ProductQueueKind.review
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

  Widget _buildSummary(ProductQueueConfig config) {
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
              context.localizeFallback(config.summary),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            context.l10n.isEnglish
                ? '${_items.length} products'
                : '${_items.length} 件商品',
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

  Widget _buildListHeader(ProductQueueConfig config) {
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.localizeFallback(config.listTitle),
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
          hintText: context.tr('ui.search_product_name_code', '搜索商品名称或编码'),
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
                  tooltip: context.tr('ui.clear_search', '清空搜索'),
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
