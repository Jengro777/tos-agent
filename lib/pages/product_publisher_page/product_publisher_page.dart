import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../controllers/ai_chat_controller.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_optimization.dart';
import '../../models/merchant_catalog.dart';
import '../../models/merchant_product.dart';
import '../../models/model_availability.dart';
import '../../models/model_capabilities.dart';
import '../../models/product_media_image.dart';
import '../../models/seller_account.dart';
import '../../models/sku_spec_image.dart';
import '../../services/ai/ai_gateway_service.dart';
import '../../services/ai/ai_optimization_service.dart';
import '../../services/ai/gemini_response.dart';
import '../../services/ai/product_generation_service.dart';
import '../../services/ai/product_image_language_service.dart';
import '../../services/media/product_material_validation.dart';
import '../../services/media/upload_types.dart';
import '../../services/merchant/merchant_api_service.dart';
import '../../services/merchant/merchant_publish_mapper.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ai_chat_panel.dart';
import '../../widgets/ai_workspace_panel.dart';
import '../../widgets/material_panel.dart';
import '../../widgets/product_info_tab.dart';
import '../../widgets/prompt_editor_dialog.dart';
import '../../widgets/ui_kit.dart';

part 'parts/product_publisher_build.dart';
part 'parts/media_generation.dart';
part 'parts/messaging.dart';
part 'parts/model_catalog.dart';
part 'parts/product_generation.dart';
part 'parts/product_submission.dart';
part 'parts/workspace_state.dart';
part 'widgets/product_rail_widgets.dart';
part 'widgets/publisher_dialogs.dart';
part 'widgets/publisher_model_picker.dart';
part 'widgets/top_navigation.dart';

class ProductPublisherPage extends StatefulWidget {
  const ProductPublisherPage({
    super.key,
    this.draftName,
    this.draftId,
    this.onBack,
    this.defaultModel = '',
    this.onDefaultModelChanged,
    this.activeStore,
    this.onOpenStoreSwitcher,
    this.onEnsureActiveStore,
    this.onDraftSaved,
    this.merchantApiFactory,
    this.aiGatewayService,
    this.publishProductSystemPrompt = defaultPublishProductSystemPrompt,
    this.assistantSystemPrompt = defaultAssistantSystemPrompt,
  });

  final AiGatewayService? aiGatewayService;
  final String publishProductSystemPrompt;
  final String assistantSystemPrompt;
  final String? draftName;
  final String? draftId;
  final VoidCallback? onBack;
  final String defaultModel;
  final ValueChanged<String>? onDefaultModelChanged;
  final SellerSession? activeStore;
  final VoidCallback? onOpenStoreSwitcher;
  final Future<SellerSession> Function()? onEnsureActiveStore;
  final VoidCallback? onDraftSaved;
  final MerchantApiService Function(SellerSession session)? merchantApiFactory;

  @override
  State<ProductPublisherPage> createState() => _ProductPublisherPageState();
}

class _ProductPublisherPageState extends State<ProductPublisherPage> {
  List<_PublisherModelOption> _modelOptions = const [];
  bool _isLoadingModels = true;
  String? _modelsError;
  int _modelCatalogRun = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _workspaceScrollController = ScrollController();
  final AiChatController _chatController = AiChatController();
  final GlobalKey<ProductInfoTabState> _productFormKey =
      GlobalKey<ProductInfoTabState>();
  final GlobalKey<MaterialPanelState> _materialPanelKey =
      GlobalKey<MaterialPanelState>();
  late final AiGatewayService _aiGateway;
  String? _analysisResultJson;
  List<PickedUpload> _verifiedSourceUploads = const [];
  bool _isAnalyzing = false;
  bool _isAnalysisComplete = false;
  bool _isAiSending = false;
  int _analysisRun = 0;
  int _resetRun = 0;
  int _optimizationRevision = 0;
  int _activeEditorTab = 0;
  AiOptimizationKind? _optimizationKind;
  AiEditTarget _selectedAiTarget = AiEditTarget.productCategory;
  Set<String> _selectedAiAssetLabels = const {};
  AiEditTarget _selectedOtherAiTarget = AiEditTarget.services;
  Set<String> _selectedOtherAiAssetLabels = const {};
  late String _defaultModel;
  String _userPrompt = defaultUserPrompt;
  bool _hasProductMaterials = false;
  bool _hasSelectedProductTarget = false;
  bool _hasSelectedOtherTarget = false;
  bool _isSubmitting = false;
  bool _hasDraftContent = false;
  List<MaterialProductSummary> _materialProducts = const [
    MaterialProductSummary(label: '商品 A', materialCount: 0, active: true),
  ];
  MerchantProductDetail? _draftDetail;
  Future<void>? _catalogLoad;
  String? _catalogStoreKey;
  List<MerchantCategory> _categories = const [];
  List<MerchantBrand> _brands = const [];
  OverlayEntry? _messageEntry;
  Timer? _messageTimer;
  int _messageRun = 0;

  @override
  void initState() {
    super.initState();
    _defaultModel = widget.defaultModel;
    _aiGateway = widget.aiGatewayService ?? AiGatewayService();
    _chatController.addListener(_handleAiChatChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadModels());
      unawaited(_loadMerchantCatalog());
      unawaited(_loadDraftDetail());
    });
  }

  @override
  void didUpdateWidget(covariant ProductPublisherPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.defaultModel != oldWidget.defaultModel) {
      final selected = widget.defaultModel.trim();
      _defaultModel = selected;
      if (selected.isNotEmpty &&
          !_modelOptions.any((option) => option.model == selected)) {
        _modelOptions = [_fallbackModelOption(selected), ..._modelOptions];
      }
    }
    if (widget.activeStore?.key != oldWidget.activeStore?.key ||
        widget.activeStore?.token.accessToken !=
            oldWidget.activeStore?.token.accessToken) {
      _invalidateGeneration();
      _categories = const [];
      _brands = const [];
      _draftDetail = null;
      unawaited(_loadModels());
      unawaited(_loadMerchantCatalog());
      unawaited(_loadDraftDetail());
    }
    if (widget.draftId != oldWidget.draftId) {
      _invalidateGeneration();
      _draftDetail = null;
      unawaited(_loadDraftDetail());
    }
  }

  @override
  void dispose() {
    _dismissMessage();
    _workspaceScrollController.dispose();
    _chatController.removeListener(_handleAiChatChanged);
    _chatController.dispose();
    if (widget.aiGatewayService == null) _aiGateway.close();
    super.dispose();
  }

  void _updateState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) => _buildPage(context);
}
