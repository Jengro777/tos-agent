import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app_version.dart';
import '../../l10n/app_localizations.dart';
import '../../models/merchant_product.dart';
import '../../models/seller_account.dart';
import '../../services/ai/ai_gateway_service.dart';
import '../../services/merchant/merchant_api_service.dart';
import '../../services/merchant/seller_auth_service.dart';
import '../../services/platform/client_download_service.dart';
import '../../services/platform/client_platform.dart';
import '../../services/platform/client_update_service.dart';
import '../../services/platform/page_refresh.dart';
import '../../theme/app_theme.dart';
import '../../widgets/client_download_dialog.dart';
import '../../widgets/client_update_dialog.dart';
import '../../widgets/language_menu.dart';
import '../../widgets/prompt_editor_dialog.dart';
import '../../widgets/seller_store_logo.dart';
import '../../widgets/seller_store_switcher_dialog.dart';
import '../draft_box_page/draft_box_page.dart';
import '../global_login_page/global_login_page.dart';
import '../model_page/model_page.dart';
import '../pending_review_page/pending_review_page.dart';
import '../product_publisher_page/product_publisher_page.dart';
import '../prompt_page/prompt_page.dart';

part 'widgets/compact_navigation.dart';
part 'widgets/workspace_account_menu.dart';
part 'widgets/workspace_sidebar.dart';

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
    required this.language,
    required this.onLanguageChanged,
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
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;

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
        language: widget.language,
        onLanguageChanged: widget.onLanguageChanged,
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
                  language: widget.language,
                  onLanguageChanged: widget.onLanguageChanged,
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
                language: widget.language,
                onLanguageChanged: widget.onLanguageChanged,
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
