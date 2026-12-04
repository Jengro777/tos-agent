part of '../product_publisher_page.dart';

class _PublisherModelPickerPopover extends StatefulWidget {
  const _PublisherModelPickerPopover({
    required this.width,
    required this.height,
    required this.options,
    required this.initialValue,
    required this.onRefresh,
  });

  final double width;
  final double height;
  final List<_PublisherModelOption> options;
  final String initialValue;
  final Future<List<_PublisherModelOption>> Function() onRefresh;

  @override
  State<_PublisherModelPickerPopover> createState() =>
      _PublisherModelPickerPopoverState();
}

class _PublisherModelPickerPopoverState
    extends State<_PublisherModelPickerPopover> {
  late List<_PublisherModelOption> _options;
  late List<_PublisherModelProviderGroup> _groups;
  late int _selectedGroupIndex;
  bool _showAll = false;
  bool _isRefreshing = false;
  String? _refreshError;

  @override
  void initState() {
    super.initState();
    _options = widget.options;
    _rebuildGroups();
  }

  void _rebuildGroups() {
    _groups = [];
    for (final option in _options) {
      final index = _groups.indexWhere(
        (group) => group.provider == option.provider,
      );
      if (index < 0) {
        _groups.add(
          _PublisherModelProviderGroup(
            provider: option.provider,
            options: [option],
          ),
        );
      } else {
        _groups[index].options.add(option);
      }
    }
    _selectedGroupIndex = _groups.indexWhere(
      (group) =>
          group.options.any((option) => option.model == widget.initialValue),
    );
    if (_selectedGroupIndex < 0) _selectedGroupIndex = 0;
  }

  Future<void> _refreshModels() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _refreshError = null;
    });
    try {
      final refreshed = await widget.onRefresh();
      if (!mounted) return;
      if (refreshed.isEmpty) {
        setState(() {
          _isRefreshing = false;
          _refreshError = '模型同步失败，请稍后重试';
        });
        return;
      }
      setState(() {
        _options = List.unmodifiable(refreshed);
        _rebuildGroups();
        _isRefreshing = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _isRefreshing = false;
        _refreshError = '模型同步失败，请稍后重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasRecommendations = _options.any((option) => option.isRecommended);
    final showingAll = _showAll || !hasRecommendations;
    final activeProvider = _groups[_selectedGroupIndex].provider;
    final visibleGroups = <_PublisherModelProviderGroup>[];
    for (final group in _groups) {
      final options = showingAll
          ? group.options
          : group.options
                .where(
                  (option) =>
                      option.isRecommended ||
                      option.model == widget.initialValue,
                )
                .toList(growable: false);
      if (options.isEmpty) continue;
      visibleGroups.add(
        _PublisherModelProviderGroup(
          provider: group.provider,
          options: options,
        ),
      );
    }
    var visibleGroupIndex = visibleGroups.indexWhere(
      (group) => group.provider == activeProvider,
    );
    if (visibleGroupIndex < 0) visibleGroupIndex = 0;
    final selectedGroup = visibleGroups[visibleGroupIndex];
    return Material(
      key: const Key('publisher-model-popover'),
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 18,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('ui.select_default_model', '选择默认模型'),
                          style: const TextStyle(
                            color: AppColors.gray800,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _isRefreshing
                              ? context.tr(
                                  'ui.syncing_latest_models',
                                  '正在从服务商同步最新模型...',
                                )
                              : context.localizeFallback(
                                  _refreshError ??
                                      (hasRecommendations
                                          ? '优先展示最新通用模型，可切换查看全部'
                                          : '按服务商切换，选择用于商品生成的模型'),
                                ),
                          style: TextStyle(
                            color: _refreshError == null
                                ? AppColors.textFaint
                                : AppColors.red,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('publisher-model-refresh'),
                    onPressed: _isRefreshing ? null : _refreshModels,
                    tooltip: context.tr('ui.sync_model_list', '同步模型列表'),
                    visualDensity: VisualDensity.compact,
                    icon: _isRefreshing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 1.8),
                          )
                        : const Icon(
                            Icons.refresh_rounded,
                            size: 19,
                            color: AppColors.textMuted,
                          ),
                  ),
                  if (hasRecommendations)
                    TextButton(
                      key: const Key('publisher-model-show-all'),
                      onPressed: () => setState(() => _showAll = !_showAll),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: const TextStyle(fontSize: 11),
                      ),
                      child: Text(
                        _showAll
                            ? context.tr('ui.recommended_only', '只看推荐')
                            : context.tr('ui.view_all', '查看全部'),
                      ),
                    ),
                  IconButton(
                    key: const Key('publisher-model-picker-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: context.tr('common.close', '关闭'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 19,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.gray100),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  for (var index = 0; index < visibleGroups.length; index++)
                    Padding(
                      padding: EdgeInsets.only(
                        right: index == visibleGroups.length - 1 ? 0 : 8,
                      ),
                      child: _PublisherModelProviderTab(
                        key: Key('publisher-model-provider-tab-$index'),
                        group: visibleGroups[index],
                        selected: index == visibleGroupIndex,
                        onTap: () {
                          final provider = visibleGroups[index].provider;
                          setState(() {
                            _selectedGroupIndex = _groups.indexWhere(
                              (group) => group.provider == provider,
                            );
                          });
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                key: ValueKey(
                  '${selectedGroup.provider}-${showingAll ? 'all' : 'recommended'}',
                ),
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                itemCount: selectedGroup.options.length,
                separatorBuilder: (context, index) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final option = selectedGroup.options[index];
                  return _PublisherModelChoice(
                    key: Key('publisher-default-model-option-$index'),
                    option: option,
                    selected: option.model == widget.initialValue,
                    onTap: () => Navigator.of(context).pop(option.model),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublisherModelProviderGroup {
  _PublisherModelProviderGroup({required this.provider, required this.options});

  final String provider;
  final List<_PublisherModelOption> options;
}

class _PublisherModelProviderTab extends StatelessWidget {
  const _PublisherModelProviderTab({
    super.key,
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final _PublisherModelProviderGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.purple50 : AppColors.gray50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.purple100 : AppColors.gray100,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                group.provider,
                style: TextStyle(
                  color: selected
                      ? AppColors.purple700
                      : AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? Colors.white : AppColors.gray100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${group.options.length}',
                  style: TextStyle(
                    color: selected ? AppColors.purple600 : AppColors.textFaint,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PublisherModelChoice extends StatelessWidget {
  const _PublisherModelChoice({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _PublisherModelOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.purple50 : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.purple100 : AppColors.gray100,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: selected ? Colors.white : AppColors.gray50,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.purple100 : AppColors.gray100,
                  ),
                ),
                child: Icon(
                  _providerIcon(option.provider),
                  size: 16,
                  color: selected
                      ? AppColors.purple600
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${option.model} · ${option.provider}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      option.credential,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: AppColors.purple600,
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textFaint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _providerIcon(String provider) {
  return switch (provider) {
    'OpenAI' => Icons.blur_circular_rounded,
    '千问' => Icons.auto_awesome_rounded,
    '深度求索' => Icons.psychology_alt_outlined,
    '智谱' => Icons.auto_awesome_motion_rounded,
    'Gemini' => Icons.auto_awesome_rounded,
    _ => Icons.hub_outlined,
  };
}
