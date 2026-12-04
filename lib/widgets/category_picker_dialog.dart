import 'package:material_ui/material_ui.dart';

import '../models/merchant_product.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class CategoryPickerSelection {
  const CategoryPickerSelection({required this.category, this.rate});

  final MerchantCategory category;
  final MerchantCategoryRate? rate;
}

class CategoryPickerDialog extends StatefulWidget {
  const CategoryPickerDialog({
    super.key,
    required this.categories,
    this.selectedPath = '',
    this.initialRate,
    this.tradeForm,
    this.loadRate,
  });

  final List<MerchantCategory> categories;
  final String selectedPath;
  final MerchantCategoryRate? initialRate;
  final int? tradeForm;
  final Future<MerchantCategoryRate> Function(String categoryId)? loadRate;

  @override
  State<CategoryPickerDialog> createState() => _CategoryPickerDialogState();
}

class _CategoryPickerDialogState extends State<CategoryPickerDialog> {
  static const _accent = Color(0xFF13A8A8);
  final TextEditingController _searchController = TextEditingController();
  late final _CategoryNode _tree;
  late List<_CategoryNode> _activePath;
  MerchantCategory? _selected;
  MerchantCategoryRate? _rate;
  bool _isLoadingRate = false;
  bool _rateFailed = false;
  int _rateRequest = 0;

  @override
  void initState() {
    super.initState();
    _tree = _buildCategoryTree(widget.categories);
    _selectExistingCategory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _selectExistingCategory() {
    final normalized = _normalize(widget.selectedPath);
    _selected = widget.categories.cast<MerchantCategory?>().firstWhere(
      (category) => _normalize(category?.path ?? '') == normalized,
      orElse: () => null,
    );
    _rate = _selected == null ? null : widget.initialRate;
    _activePath = _selected == null
        ? const []
        : _pathToCategory(_tree, _selected!);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dialogWidth = (size.width - 32).clamp(320.0, 1040.0);
    final dialogHeight = (size.height - 48).clamp(420.0, 760.0);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: SizedBox(
        key: const Key('category-picker-dialog'),
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: TextField(
                key: const Key('category-picker-search'),
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: context.tr(
                    'ui.search_category_name_full',
                    '搜索分类名称或完整路径',
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: AppColors.textFaint,
                  ),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: context.tr('ui.clear_search', '清空搜索'),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded, size: 17),
                        ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: _searchController.text.trim().isEmpty
                      ? _buildCascade()
                      : _buildSearchResults(),
                ),
              ),
            ),
            _buildSelectionSummary(),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 13),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.tr('ui.select_category', '选择商品分类'),
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            key: const Key('category-picker-close'),
            tooltip: context.tr('common.close', '关闭'),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildCascade() {
    final visibleNodes = <List<_CategoryNode>>[];
    for (var depth = 0; depth <= _activePath.length; depth++) {
      final parentPath = _activePath.take(depth).toList();
      final parent = parentPath.isEmpty ? _tree : parentPath.last;
      final children = parent.children;
      if (children.isEmpty) break;
      visibleNodes.add(children);
    }
    if (visibleNodes.isEmpty) {
      return Center(
        child: Text(
          context.tr('ui.no_product_d01381', '暂无可用商品分类'),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var depth = 0; depth < visibleNodes.length; depth++)
              _buildColumn(depth, visibleNodes[depth]),
          ],
        ),
      ),
    );
  }

  Widget _buildColumn(int depth, List<_CategoryNode> nodes) {
    return SizedBox(
      key: Key('category-picker-column-$depth'),
      width: 238,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: AppColors.border)),
        ),
        child: ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: nodes.length,
          itemBuilder: (context, index) {
            final node = nodes[index];
            final active =
                depth < _activePath.length &&
                identical(_activePath[depth], node);
            final selected =
                node.category != null &&
                _selected?.id == node.category?.id &&
                _normalize(_selected?.path ?? '') ==
                    _normalize(node.category?.path ?? '');
            return InkWell(
              onTap: () => _selectNode(depth, node),
              child: Container(
                constraints: const BoxConstraints(minHeight: 42),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                color: active ? const Color(0xFFF2FAFA) : Colors.white,
                child: Row(
                  children: [
                    if (selected) ...[
                      const Icon(Icons.check_rounded, size: 16, color: _accent),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        node.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected || active
                              ? _accent
                              : AppColors.gray700,
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (node.children.isNotEmpty)
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: AppColors.textFaint,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    final query = _searchController.text.trim().toLowerCase();
    final results =
        widget.categories
            .where((category) => category.path.toLowerCase().contains(query))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    if (results.isEmpty) {
      return Center(
        child: Text(
          context.tr('ui.no_matching_categories_try', '没有匹配的分类，请尝试其他关键词'),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: results.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, indent: 16, endIndent: 16),
      itemBuilder: (context, index) {
        final category = results[index];
        final selected = _selected?.id == category.id;
        final parts = _pathParts(category.path);
        return InkWell(
          key: Key('category-search-result-${category.id}'),
          onTap: () => _selectCategory(category),
          child: Container(
            color: selected ? const Color(0xFFF2FAFA) : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Row(
              children: [
                if (selected)
                  const Icon(Icons.check_rounded, size: 17, color: _accent)
                else
                  const Icon(
                    Icons.folder_outlined,
                    size: 17,
                    color: AppColors.textFaint,
                  ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        parts.last,
                        style: TextStyle(
                          color: selected ? _accent : AppColors.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (parts.length > 1) ...[
                        const SizedBox(height: 2),
                        Text(
                          parts.take(parts.length - 1).join(' > '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textFaint,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelectionSummary() {
    final selected = _selected;
    final vatLabel = switch (widget.tradeForm) {
      1 => context.tr('ui.domestic_vat', '本土增值税'),
      2 => context.tr('ui.cross_border_vat', '跨境增值税'),
      _ => context.tr('ui.vat', '增值税'),
    };
    final vatValue = switch (widget.tradeForm) {
      1 => _rate?.localTradeVat,
      2 => _rate?.crossborderTradeVat,
      _ => _rate?.localTradeVat ?? _rate?.crossborderTradeVat,
    };
    final values = <String>[
      '$vatLabel ${_formatPercent(vatValue)}',
      context.l10n.isEnglish
          ? 'Commission ${_formatPercent(_rate?.commissionPercentage)}'
          : '抽佣比例 ${_formatPercent(_rate?.commissionPercentage)}',
    ];
    return Container(
      key: const Key('category-picker-summary'),
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF8F8),
        border: Border.all(color: _accent.withValues(alpha: 0.75)),
        borderRadius: BorderRadius.circular(2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final path = Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: context.tr('ui.selected', '已选：'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(
                  text:
                      selected?.path ??
                      context.tr('ui.select_category_575c', '请选择分类'),
                ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          );
          final rates = Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final value in values)
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          );
          if (constraints.maxWidth < 650) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                path,
                if (_isLoadingRate || _rateFailed) ...[
                  const SizedBox(height: 4),
                  _buildRateStatus(),
                ],
                const SizedBox(height: 7),
                rates,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: path),
              if (_isLoadingRate || _rateFailed) ...[
                _buildRateStatus(),
                const SizedBox(width: 10),
              ],
              rates,
            ],
          );
        },
      ),
    );
  }

  Widget _buildRateStatus() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_isLoadingRate)
          const SizedBox(
            width: 11,
            height: 11,
            child: CircularProgressIndicator(strokeWidth: 1.5, color: _accent),
          ),
        if (_isLoadingRate) const SizedBox(width: 5),
        Text(
          _isLoadingRate
              ? context.tr('ui.loading_rates', '正在获取费率...')
              : context.tr('ui.failed_load_rates', '费率获取失败'),
          style: TextStyle(
            color: _isLoadingRate ? _accent : AppColors.red,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildActions() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.softBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AppButton(
            label: context.tr('common.cancel', '取消'),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          AppButton(
            key: const Key('category-picker-confirm'),
            label: context.tr('ui.select', '确认选择'),
            onPressed: _selected == null || _isLoadingRate
                ? null
                : () => Navigator.of(context).pop(
                    CategoryPickerSelection(category: _selected!, rate: _rate),
                  ),
            variant: AppButtonVariant.primary,
          ),
        ],
      ),
    );
  }

  void _selectNode(int depth, _CategoryNode node) {
    setState(() {
      _activePath = [..._activePath.take(depth), node];
    });
    final category = node.category;
    if (category != null) _selectCategory(category);
  }

  Future<void> _selectCategory(MerchantCategory category) async {
    final request = ++_rateRequest;
    final cached =
        widget.initialRate != null &&
        _normalize(category.path) == _normalize(widget.selectedPath);
    setState(() {
      _selected = category;
      _activePath = _pathToCategory(_tree, category);
      _rate = cached ? widget.initialRate : null;
      _isLoadingRate = !cached && widget.loadRate != null;
      _rateFailed = false;
    });
    final loader = widget.loadRate;
    if (cached || loader == null) return;
    try {
      final rate = await loader(category.id);
      if (!mounted || request != _rateRequest) return;
      setState(() {
        _rate = rate;
        _isLoadingRate = false;
      });
    } on Object {
      if (!mounted || request != _rateRequest) return;
      setState(() {
        _rateFailed = true;
        _isLoadingRate = false;
      });
    }
  }
}

class _CategoryNode {
  _CategoryNode(this.name);

  final String name;
  final Map<String, _CategoryNode> childMap = {};
  MerchantCategory? category;

  List<_CategoryNode> get children {
    final nodes = childMap.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return nodes;
  }
}

_CategoryNode _buildCategoryTree(List<MerchantCategory> categories) {
  final root = _CategoryNode('');
  for (final category in categories) {
    final parts = _pathParts(category.path);
    if (parts.isEmpty) continue;
    var parent = root;
    for (final part in parts) {
      parent = parent.childMap.putIfAbsent(part, () => _CategoryNode(part));
    }
    parent.category = category;
  }
  return root;
}

List<_CategoryNode> _pathToCategory(
  _CategoryNode root,
  MerchantCategory category,
) {
  final result = <_CategoryNode>[];
  var parent = root;
  for (final part in _pathParts(category.path)) {
    final node = parent.childMap[part];
    if (node == null) return result;
    result.add(node);
    parent = node;
  }
  return result;
}

List<String> _pathParts(String path) => path
    .split(RegExp(r'\s*>\s*'))
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .toList();

String _normalize(String value) => _pathParts(value).join('>').toLowerCase();

String _formatPercent(double? value) {
  if (value == null || !value.isFinite) return '0%';
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return '$text%';
}
