import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_version.dart';
import '../models/merchant_product.dart';
import '../models/seller_account.dart';
import '../services/ai_gateway_service.dart';
import '../services/client_download_service.dart';
import '../services/client_platform.dart';
import '../services/client_update_service.dart';
import '../services/page_refresh.dart';
import '../services/seller_auth_service.dart';
import '../services/merchant_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/client_download_dialog.dart';
import '../widgets/client_update_dialog.dart';
import '../widgets/prompt_editor_dialog.dart';
import '../widgets/seller_store_logo.dart';
import '../widgets/seller_store_switcher_dialog.dart';
import 'global_login_page.dart';
import 'model_page.dart';
import 'product_queue_pages.dart';
import 'product_publisher_page.dart';
import 'prompt_page.dart';

class AppShellPage extends StatefulWidget {
  const AppShellPage({
    super.key,
    this.sellerAuthService,
    this.aiGatewayService,
    this.clientDownloadService,
    this.merchantApiFactory,
    this.initialStores = const [],
    this.currentVersion,
    this.updatePlatform,
    this.checkForUpdates = true,
    this.refreshPage,
  });

  final SellerAuthService? sellerAuthService;
  final AiGatewayService? aiGatewayService;
  final ClientDownloadService? clientDownloadService;
  final MerchantApiService Function(SellerSession session)? merchantApiFactory;
  final List<SellerSession> initialStores;
  final String? currentVersion;
  final String? updatePlatform;
  final bool checkForUpdates;
  final Future<void> Function()? refreshPage;

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage> {
  late final SellerAuthService _sellerAuthService;
  late final AiGatewayService _aiGatewayService;
  late final ClientDownloadService _clientDownloadService;
  int _selectedIndex = 0;
  String? _editingDraftName;
  String? _editingDraftId;
  int _draftRefreshRevision = 0;
  int _reviewRefreshRevision = 0;
  String _defaultModel = '';
  String _publishProductSystemPrompt = defaultPublishProductSystemPrompt;
  String _assistantSystemPrompt = defaultAssistantSystemPrompt;
  final Map<String, SellerSession> _stores = {};
  final List<String> _storeOrder = [];
  String? _activeStoreKey;

  static const _publishDestination = _NavigationDestination(
    label: '发布商品',
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2_rounded,
  );
  static const _draftsDestination = _NavigationDestination(
    label: '草稿箱',
    icon: Icons.drafts_outlined,
    selectedIcon: Icons.drafts_rounded,
  );
  static const _reviewDestination = _NavigationDestination(
    label: '等待审核',
    icon: Icons.pending_actions_outlined,
    selectedIcon: Icons.pending_actions_rounded,
  );
  static const _modelDestination = _NavigationDestination(
    label: '模型',
    icon: Icons.memory_outlined,
    selectedIcon: Icons.memory_rounded,
  );
  static const _promptDestination = _NavigationDestination(
    label: 'Prompt',
    icon: Icons.terminal_outlined,
    selectedIcon: Icons.terminal_rounded,
  );

  static const _sidebarDestinations = [
    _publishDestination,
    _draftsDestination,
    _reviewDestination,
  ];

  static const _compactDestinations = [
    _publishDestination,
    _draftsDestination,
    _reviewDestination,
    _modelDestination,
    _promptDestination,
  ];

  SellerSession? get _activeStore {
    final key = _activeStoreKey;
    return key == null ? null : _stores[key];
  }

  @override
  void initState() {
    super.initState();
    _sellerAuthService = widget.sellerAuthService ?? SellerAuthService();
    _aiGatewayService = widget.aiGatewayService ?? AiGatewayService();
    _clientDownloadService =
        widget.clientDownloadService ?? ClientDownloadService();
    for (final store in widget.initialStores) {
      if (_stores.containsKey(store.key)) continue;
      _stores[store.key] = store;
      _storeOrder.add(store.key);
    }
    _activeStoreKey = _storeOrder.isEmpty ? null : _storeOrder.last;
    if (widget.checkForUpdates) {
      final platform = widget.updatePlatform ?? currentClientPlatform();
      if (platform != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_checkForUpdates(platform));
        });
      }
    }
  }

  @override
  void dispose() {
    if (widget.clientDownloadService == null) {
      _clientDownloadService.close();
    }
    if (widget.aiGatewayService == null) {
      _aiGatewayService.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_activeStore == null) {
      return GlobalLoginPage(
        authService: _sellerAuthService,
        clientDownloadService: _clientDownloadService,
        onLoggedIn: _addStore,
      );
    }

    final pages = <Widget>[
      ProductPublisherPage(
        defaultModel: _defaultModel,
        onDefaultModelChanged: _changeDefaultModel,
        activeStore: _activeStore,
        onOpenStoreSwitcher: _openStoreSwitcher,
        onEnsureActiveStore: _ensureActiveStore,
        onDraftSaved: () => _selectDestination(1),
        merchantApiFactory: _createMerchantApi,
        aiGatewayService: _aiGatewayService,
        publishProductSystemPrompt: _publishProductSystemPrompt,
        assistantSystemPrompt: _assistantSystemPrompt,
      ),
      _editingDraftName == null
          ? DraftBoxPage(
              loadItems: _loadDrafts,
              refreshRevision: _draftRefreshRevision,
              onEditDraft: _openDraftEditor,
              onCreateDraft: () => _selectDestination(0),
            )
          : ProductPublisherPage(
              key: ValueKey('draft-editor-$_editingDraftName'),
              draftName: _editingDraftName,
              draftId: _editingDraftId,
              defaultModel: _defaultModel,
              onDefaultModelChanged: _changeDefaultModel,
              onBack: _closeDraftEditor,
              activeStore: _activeStore,
              onOpenStoreSwitcher: _openStoreSwitcher,
              onEnsureActiveStore: _ensureActiveStore,
              merchantApiFactory: _createMerchantApi,
              aiGatewayService: _aiGatewayService,
              publishProductSystemPrompt: _publishProductSystemPrompt,
              assistantSystemPrompt: _assistantSystemPrompt,
            ),
      PendingReviewPage(
        loadItems: _loadPendingReview,
        refreshRevision: _reviewRefreshRevision,
        loadReviewDetail: _loadReviewDetail,
      ),
      ModelPage(
        activeStore: _activeStore!,
        aiGatewayService: _aiGatewayService,
        defaultModel: _defaultModel,
        onDefaultModelChanged: _changeDefaultModel,
      ),
      PromptPage(
        publishProductPrompt: _publishProductSystemPrompt,
        assistantPrompt: _assistantSystemPrompt,
        onPublishProductSaved: _changePublishProductSystemPrompt,
        onAssistantSaved: _changeAssistantSystemPrompt,
      ),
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
                  destinations: _sidebarDestinations,
                  onSelected: _selectDestination,
                  activeStore: _activeStore,
                  onManageStores: _openStoreSwitcher,
                  onOpenPrompt: () => _selectDestination(4),
                  onOpenModel: () => _selectDestination(3),
                  onDownloadClient: _openClientDownload,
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
                destinations: _compactDestinations,
                onSelected: _selectDestination,
                onDownloadClient: _openClientDownload,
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
        _editingDraftId = null;
      } else {
        _selectedIndex = index;
        if (index != 1) {
          _editingDraftName = null;
          _editingDraftId = null;
        }
        if (index == 1) _draftRefreshRevision++;
        if (index == 2) _reviewRefreshRevision++;
      }
    });
  }

  void _openClientDownload() {
    unawaited(
      ClientDownloadDialog.show(context, service: _clientDownloadService),
    );
  }

  Future<void> _checkForUpdates(String platform) async {
    try {
      final update =
          await ClientUpdateService(downloadService: _clientDownloadService)
              .check(
                currentVersion: widget.currentVersion ?? AppVersion.value,
                platform: platform,
              );
      if (!mounted || update == null) return;
      await ClientUpdateDialog.show(
        context,
        service: _clientDownloadService,
        update: update,
        refreshPage: widget.refreshPage ?? refreshCurrentPage,
      );
    } on Object catch (error) {
      debugPrint('Client update check skipped: $error');
    }
  }

  void _openDraftEditor(MerchantProductSummary draft) {
    setState(() {
      _editingDraftName = draft.title;
      _editingDraftId = draft.id;
      _selectedIndex = 1;
    });
  }

  void _closeDraftEditor() {
    setState(() {
      _editingDraftName = null;
      _editingDraftId = null;
    });
  }

  void _changeDefaultModel(String model) {
    setState(() => _defaultModel = model);
  }

  void _changePublishProductSystemPrompt(String prompt) {
    setState(() => _publishProductSystemPrompt = prompt);
  }

  void _changeAssistantSystemPrompt(String prompt) {
    setState(() => _assistantSystemPrompt = prompt);
  }

  Future<void> _openStoreSwitcher() async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (context) => SellerStoreSwitcherDialog(
        authService: _sellerAuthService,
        stores: [for (final key in _storeOrder) ?_stores[key]],
        activeStoreKey: _activeStoreKey,
        onSelect: _selectStore,
        onLogout: _logoutStore,
        onLoggedIn: _addStore,
      ),
    );
  }

  void _addStore(SellerSession store) {
    setState(() {
      if (!_stores.containsKey(store.key)) {
        _storeOrder.add(store.key);
      }
      _stores[store.key] = store;
      _activeStoreKey = store.key;
    });
    _showMessage('已登录店铺 ${store.displayName}，后续操作仅使用该店铺');
  }

  void _selectStore(String key) {
    if (!_stores.containsKey(key) || key == _activeStoreKey) return;
    setState(() => _activeStoreKey = key);
    _showMessage('已切换店铺：${_stores[key]!.displayName}');
  }

  Future<SellerSession> _ensureActiveStore() async {
    final store = _activeStore;
    if (store == null) {
      throw const SellerAuthException('请先登录并选择店铺');
    }
    final token = await _sellerAuthService.ensureValid(store.token);
    if (_activeStoreKey != store.key) {
      throw const SellerAuthException('店铺账号已切换，已取消当前操作');
    }
    final refreshed = store.copyWith(token: token);
    setState(() => _stores[store.key] = refreshed);
    return refreshed;
  }

  void _logoutStore(String key) {
    if (!_stores.containsKey(key)) return;
    final wasActive = key == _activeStoreKey;
    final removed = _stores.remove(key);
    _storeOrder.remove(key);
    if (wasActive) {
      setState(() {
        _activeStoreKey = _storeOrder.isEmpty ? null : _storeOrder.last;
        if (_activeStoreKey == null) {
          _selectedIndex = 0;
          _editingDraftName = null;
          _editingDraftId = null;
        }
      });
    } else {
      setState(() {});
    }
    final next = _activeStore;
    _showMessage(
      next == null
          ? '已退出店铺 ${removed?.username ?? ''}'
          : '已退出店铺 ${removed?.username ?? ''}，当前店铺：${next.username}',
    );
  }

  Future<List<MerchantProductSummary>> _loadDrafts() {
    return _loadQueue((service) => service.loadDrafts());
  }

  Future<List<MerchantProductSummary>> _loadPendingReview() {
    return _loadQueue((service) => service.loadPendingReview());
  }

  Future<String> _loadReviewDetail(String id) async {
    final store = await _ensureActiveStore();
    final detail = await _createMerchantApi(store).loadExamineDetail(id);
    final status = detail['examineStatus']?.toString() ?? '';
    final reason = _firstMerchantText([
      detail['auditReason'],
      detail['reason'],
      detail['msg'],
    ]);
    final stage = switch (status) {
      '1' => '平台审核中',
      '2' => '审核通过',
      '3' => '审核未通过',
      '4' => '已撤销审核',
      _ => '等待审核',
    };
    return reason.isEmpty ? '当前审核状态：$stage' : '当前审核状态：$stage；$reason';
  }

  String _firstMerchantText(List<Object?> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text != 'null') return text;
    }
    return '';
  }

  Future<List<MerchantProductSummary>> _loadQueue(
    Future<List<MerchantProductSummary>> Function(MerchantApiService service)
    loader,
  ) async {
    final initialStore = _activeStore;
    if (initialStore == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final store = await _ensureActiveStore();
    final items = await loader(_createMerchantApi(store));
    if (_activeStoreKey != store.key) {
      throw const MerchantApiException('店铺账号已切换，请重新刷新列表');
    }
    return items;
  }

  MerchantApiService _createMerchantApi(SellerSession session) {
    return widget.merchantApiFactory?.call(session) ??
        MerchantApiService(session: session);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          width: 320,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
  }
}

class _WorkspaceSidebar extends StatelessWidget {
  const _WorkspaceSidebar({
    required this.selectedIndex,
    required this.destinations,
    required this.onSelected,
    required this.activeStore,
    required this.onManageStores,
    required this.onOpenPrompt,
    required this.onOpenModel,
    required this.onDownloadClient,
  });

  final int selectedIndex;
  final List<_NavigationDestination> destinations;
  final ValueChanged<int> onSelected;
  final SellerSession? activeStore;
  final VoidCallback onManageStores;
  final VoidCallback onOpenPrompt;
  final VoidCallback onOpenModel;
  final VoidCallback onDownloadClient;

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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WorkspaceAccountMenu(
                    activeStore: activeStore,
                    onManageStores: onManageStores,
                    onOpenPrompt: onOpenPrompt,
                    onOpenModel: onOpenModel,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Text(
                            '版本号 ${AppVersion.value}',
                            key: Key('app-version-label'),
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              color: AppColors.textFaint,
                              fontSize: 10,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('workspace-client-download'),
                        onPressed: onDownloadClient,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: AppColors.purple700,
                        ),
                        icon: const Icon(Icons.download_rounded, size: 13),
                        label: const Text(
                          '下载客户端',
                          style: TextStyle(fontSize: 9),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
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
                'Tospino Agent',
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
                'tospino智能工作台',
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

class _WorkspaceAccountMenu extends StatelessWidget {
  const _WorkspaceAccountMenu({
    required this.activeStore,
    required this.onManageStores,
    required this.onOpenPrompt,
    required this.onOpenModel,
  });

  final SellerSession? activeStore;
  final VoidCallback onManageStores;
  final VoidCallback onOpenPrompt;
  final VoidCallback onOpenModel;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      key: const Key('workspace-account-menu'),
      alignmentOffset: const Offset(0, -8),
      clipBehavior: Clip.none,
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Colors.white),
        surfaceTintColor: WidgetStatePropertyAll(Colors.white),
        elevation: WidgetStatePropertyAll(8),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 8)),
        minimumSize: WidgetStatePropertyAll(Size(258, 0)),
        maximumSize: WidgetStatePropertyAll(Size(258, double.infinity)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      menuChildren: [
        SizedBox(
          width: 258,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: _WorkspaceMenuHeader(activeStore: activeStore),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Divider(height: 1, color: AppColors.gray200),
        ),
        const SizedBox(height: 8),
        _WorkspaceMenuActionButton(
          itemKey: const Key('workspace-menu-stores'),
          onPressed: onManageStores,
          child: const _WorkspaceMenuItem(
            icon: Icons.storefront_rounded,
            label: '店铺切换',
            iconKey: Key('workspace-menu-store-icon'),
          ),
        ),
        _WorkspaceMenuActionButton(
          itemKey: const Key('workspace-menu-prompt'),
          onPressed: onOpenPrompt,
          child: const _WorkspaceMenuItem(
            icon: Icons.terminal_rounded,
            label: '系统 Prompt',
          ),
        ),
        _WorkspaceMenuActionButton(
          itemKey: const Key('workspace-menu-model'),
          onPressed: onOpenModel,
          child: const _WorkspaceMenuItem(
            icon: Icons.memory_rounded,
            label: '模型设置',
          ),
        ),
      ],
      builder: (context, controller, child) {
        return Semantics(
          button: true,
          label: '打开店铺与工作台菜单',
          child: InkWell(
            onTap: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: _StoreSwitcherCard(activeStore: activeStore),
          ),
        );
      },
    );
  }
}

class _WorkspaceMenuActionButton extends StatelessWidget {
  const _WorkspaceMenuActionButton({
    required this.itemKey,
    required this.onPressed,
    required this.child,
  });

  final Key itemKey;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MenuItemButton(
      key: itemKey,
      onPressed: onPressed,
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(258, 48)),
        padding: WidgetStatePropertyAll(EdgeInsets.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        overlayColor: WidgetStatePropertyAll(AppColors.gray50),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
      ),
      child: Container(
        width: 242,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: child,
      ),
    );
  }
}

class _WorkspaceMenuHeader extends StatelessWidget {
  const _WorkspaceMenuHeader({required this.activeStore});

  final SellerSession? activeStore;

  @override
  Widget build(BuildContext context) {
    final store = activeStore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SellerStoreLogo(
              imageUrl: store?.displayStoreLogoUrl,
              size: 34,
              fallbackIcon: store == null
                  ? Icons.person_outline_rounded
                  : Icons.storefront_rounded,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store?.displayStoreName ?? '本地工作区',
                    key: const Key('workspace-store-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    store == null ? '尚未登录店铺' : '当前店铺 · ${store.tradeTypeLabel}',
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.unfold_less_rounded,
              size: 15,
              color: AppColors.textFaint,
            ),
          ],
        ),
        if (store != null) ...[
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.gray50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.gray100),
            ),
            child: Column(
              children: [
                _WorkspaceStoreMetaLine(
                  label: '登录账号',
                  value: store.displayLoginAccount,
                ),
                if (store.displayStoreCode != null) ...[
                  const SizedBox(height: 4),
                  _WorkspaceStoreMetaLine(
                    label: '店铺编码',
                    value: store.displayStoreCode!,
                  ),
                ],
                if (store.displayStoreId != null) ...[
                  const SizedBox(height: 4),
                  _WorkspaceStoreMetaLine(
                    label: '店铺 ID',
                    value: store.displayStoreId!,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WorkspaceStoreMetaLine extends StatelessWidget {
  const _WorkspaceStoreMetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textFaint, fontSize: 8),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: Key('workspace-store-$label'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkspaceMenuItem extends StatelessWidget {
  const _WorkspaceMenuItem({
    required this.icon,
    required this.label,
    this.iconKey,
  });

  final IconData icon;
  final String label;
  final Key? iconKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, key: iconKey, size: 17, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _StoreSwitcherCard extends StatelessWidget {
  const _StoreSwitcherCard({required this.activeStore});

  final SellerSession? activeStore;

  @override
  Widget build(BuildContext context) {
    final store = activeStore;
    return Ink(
      key: const Key('store-switcher-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: store == null ? AppColors.gray100 : AppColors.green50,
        ),
      ),
      child: Row(
        children: [
          SellerStoreLogo(
            imageUrl: store?.displayStoreLogoUrl,
            size: 32,
            fallbackIcon: store == null
                ? Icons.person_outline_rounded
                : Icons.storefront_rounded,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store?.displayStoreName ?? '本地工作区',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.gray700,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  store == null
                      ? '点击登录店铺'
                      : '${store.tradeTypeLabel} · ${store.displayLoginAccount}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.unfold_more_rounded,
            size: 15,
            color: AppColors.textFaint,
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
    required this.onDownloadClient,
  });

  final int selectedIndex;
  final List<_NavigationDestination> destinations;
  final ValueChanged<int> onSelected;
  final VoidCallback onDownloadClient;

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
            Expanded(
              child: _CompactNavigationItem(
                key: const Key('compact-client-download'),
                destination: const _NavigationDestination(
                  label: '下载',
                  icon: Icons.download_outlined,
                  selectedIcon: Icons.download_rounded,
                ),
                selected: false,
                onTap: onDownloadClient,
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
