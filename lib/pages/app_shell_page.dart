import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'model_page.dart';
import 'product_queue_pages.dart';
import 'product_publisher_page.dart';

class AppShellPage extends StatefulWidget {
  const AppShellPage({super.key});

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage> {
  int _selectedIndex = 0;
  String? _editingDraftName;
  String _defaultModel = 'DeepSeek Flash';

  static const _destinations = [
    _NavigationDestination(
      label: '发布商品',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2_rounded,
    ),
    _NavigationDestination(
      label: '草稿箱',
      icon: Icons.drafts_outlined,
      selectedIcon: Icons.drafts_rounded,
    ),
    _NavigationDestination(
      label: '等待审核',
      icon: Icons.pending_actions_outlined,
      selectedIcon: Icons.pending_actions_rounded,
    ),
    _NavigationDestination(
      label: '模型',
      icon: Icons.memory_outlined,
      selectedIcon: Icons.memory_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      ProductPublisherPage(
        defaultModel: _defaultModel,
        onDefaultModelChanged: _changeDefaultModel,
      ),
      _editingDraftName == null
          ? DraftBoxPage(onEditDraft: _openDraftEditor)
          : ProductPublisherPage(
              key: ValueKey('draft-editor-$_editingDraftName'),
              draftName: _editingDraftName,
              defaultModel: _defaultModel,
              onDefaultModelChanged: _changeDefaultModel,
              onBack: _closeDraftEditor,
            ),
      const PendingReviewPage(),
      const ModelPage(),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final useSidebar = constraints.maxWidth >= 900;
          final pageStack = IndexedStack(
            index: _selectedIndex,
            children: pages,
          );

          if (useSidebar) {
            return Row(
              children: [
                _WorkspaceSidebar(
                  selectedIndex: _selectedIndex,
                  destinations: _destinations,
                  onSelected: _selectDestination,
                ),
                Expanded(child: pageStack),
              ],
            );
          }

          return Column(
            children: [
              Expanded(child: pageStack),
              _CompactNavigation(
                selectedIndex: _selectedIndex,
                destinations: _destinations,
                onSelected: _selectDestination,
              ),
            ],
          );
        },
      ),
    );
  }

  void _selectDestination(int index) {
    final wasEditingDraft = _editingDraftName != null && _selectedIndex == 1;
    setState(() {
      if (index == 1 && wasEditingDraft) {
        _editingDraftName = null;
      } else {
        _selectedIndex = index;
        if (index != 1) _editingDraftName = null;
      }
    });
  }

  void _openDraftEditor(String draftName) {
    setState(() {
      _editingDraftName = draftName;
      _selectedIndex = 1;
    });
  }

  void _closeDraftEditor() {
    setState(() => _editingDraftName = null);
  }

  void _changeDefaultModel(String model) {
    setState(() => _defaultModel = model);
  }
}

class _WorkspaceSidebar extends StatelessWidget {
  const _WorkspaceSidebar({
    required this.selectedIndex,
    required this.destinations,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<_NavigationDestination> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 216,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AppColors.gray200)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: _BrandMark(),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22),
              child: Text(
                '工作台',
                style: TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < destinations.length; index++)
              _SidebarItem(
                key: Key('sidebar-nav-$index'),
                destination: destinations[index],
                selected: selectedIndex == index,
                onTap: () => onSelected(index),
              ),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: _EnvironmentBadge(),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.textStrong,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            size: 18,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 11),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tospino AI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '商品智能工作台',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textFaint, fontSize: 10),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? AppColors.gray100 : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: AppColors.gray50,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
            child: Row(
              children: [
                Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: 18,
                  color: selected ? AppColors.textStrong : AppColors.textMuted,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    destination.label,
                    style: TextStyle(
                      color: selected
                          ? AppColors.textStrong
                          : AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AppColors.textStrong,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EnvironmentBadge extends StatelessWidget {
  const _EnvironmentBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray100),
      ),
      child: const Row(
        children: [
          Icon(Icons.cloud_done_outlined, size: 16, color: AppColors.green600),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '本地工作区',
                  style: TextStyle(
                    color: AppColors.gray700,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '数据仅保存在当前会话',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactNavigation extends StatelessWidget {
  const _CompactNavigation({
    required this.selectedIndex,
    required this.destinations,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<_NavigationDestination> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.gray200)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
        child: Row(
          children: [
            for (var index = 0; index < destinations.length; index++)
              Expanded(
                child: _CompactNavigationItem(
                  key: Key('compact-nav-$index'),
                  destination: destinations[index],
                  selected: selectedIndex == index,
                  onTap: () => onSelected(index),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CompactNavigationItem extends StatelessWidget {
  const _CompactNavigationItem({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textStrong : AppColors.textFaint;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? destination.selectedIcon : destination.icon,
              size: 21,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              destination.label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavigationDestination {
  const _NavigationDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
