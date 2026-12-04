part of '../product_publisher_page.dart';

extension _ProductPublisherWorkspaceState on _ProductPublisherPageState {
  Future<void> _loadMerchantCatalog() {
    final storeKey = widget.activeStore?.key;
    if (_catalogStoreKey == storeKey && _catalogLoad != null) {
      return _catalogLoad!;
    }
    _catalogStoreKey = storeKey;
    return _catalogLoad = _fetchMerchantCatalog();
  }

  Future<void> _fetchMerchantCatalog() async {
    final storeKey = widget.activeStore?.key;
    if (storeKey == null) {
      if (_categories.isNotEmpty || _brands.isNotEmpty) {
        _updateState(() {
          _categories = const [];
          _brands = const [];
        });
      }
      return;
    }
    try {
      final session =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
      final service = _merchantService(session);
      final catalog = await _loadCatalog(service);
      if (!mounted || widget.activeStore?.key != session.key) return;
      _updateState(() {
        _categories = catalog.categories;
        _brands = catalog.brands;
      });
    } on Object catch (error) {
      if (mounted && widget.activeStore?.key == storeKey) {
        _catalogLoad = null;
        _showMessage('平台分类与品牌加载失败：$error');
      }
    }
  }

  Future<MerchantCatalog> _loadLatestCatalog(SellerSession session) async {
    final catalog = await _loadCatalog(_merchantService(session));
    if (mounted && widget.activeStore?.key == session.key) {
      _updateState(() {
        _categories = catalog.categories;
        _brands = catalog.brands;
      });
    }
    return catalog;
  }

  Future<MerchantCatalog> _loadCatalog(MerchantApiService service) async {
    final results = await Future.wait([
      service.loadCategories(),
      service.loadBrands(),
    ]);
    return MerchantCatalog(
      categories: List.unmodifiable(results[0] as List<MerchantCategory>),
      brands: List.unmodifiable(results[1] as List<MerchantBrand>),
    );
  }

  Future<void> _loadDraftDetail() async {
    final draftId = widget.draftId;
    final storeKey = widget.activeStore?.key;
    if (draftId == null || storeKey == null) return;
    try {
      final session =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
      final detail = await _merchantService(session).loadDraftDetail(draftId);
      if (!mounted ||
          widget.draftId != draftId ||
          widget.activeStore?.key != storeKey) {
        return;
      }
      _updateState(() => _draftDetail = detail);
    } on Object catch (error) {
      if (mounted) _showMessage('草稿详情加载失败：$error');
    }
  }

  void _openPromptDialog() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (context) => PromptEditorDialog(
        initialPrompt: _userPrompt,
        onSave: (prompt) => _updateState(() => _userPrompt = prompt),
      ),
    );
  }

  void _handleOptimization(AiOptimizationKind kind, AiChatContext context) {
    _updateState(() {
      _optimizationKind = kind;
      _optimizationRevision++;
      _activeEditorTab = context == AiChatContext.other ? 1 : 0;
    });
  }

  Future<AiChatReply> _requestAiChat(AiChatRequest request) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const AiGatewayException('请先登录并选择店铺');
    }
    final form = _productFormKey.currentState;
    if (form == null) {
      throw const AiGatewayException('商品表单尚未就绪，请稍后重试');
    }
    final model = _defaultModel.trim();
    if (model.isEmpty) {
      throw const AiGatewayException('请先选择用于 AI 优化的模型');
    }
    final modelOption = _modelOptions
        .where((option) => option.model == model)
        .firstOrNull;
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final result = await AiOptimizationService(gateway: _aiGateway).optimize(
      session: session,
      model: model,
      provider: modelOption?.provider ?? _fallbackModelOption(model).provider,
      context: request.context,
      target: request.target,
      userPrompt: request.prompt,
      systemPrompt: widget.assistantSystemPrompt,
      product: form.toPublishSnapshot(),
      sourceMaterial: _materialPanelKey.currentState?.sourceDescription ?? '',
      sourceUploads: _materialPanelKey.currentState?.sourceUploads ?? const [],
      categories: _categories,
      brands: _brands,
      attachments: request.attachments,
    );
    if (result.changes.isEmpty) return result;

    final appliedFields = form.applyAiChanges(result.changes);
    final appliedChanges = [
      for (final change in result.changes)
        if (appliedFields.contains(change.field)) change,
    ];
    final skipped = [
      for (final change in result.changes)
        if (!appliedFields.contains(change.field)) change.displayLabel,
    ];
    return AiChatReply(
      summary: appliedChanges.isEmpty
          ? 'AI 返回的修改未能匹配当前表单，请补充更明确的要求后重试。'
          : result.summary,
      changes: appliedChanges,
      warnings: [
        ...result.warnings,
        if (skipped.isNotEmpty) '以下字段未回填：${skipped.join('、')}',
      ],
      applied: appliedChanges.isNotEmpty,
    );
  }

  void _selectProductAiTarget(AiEditTarget target, Set<String> assetLabels) {
    if (target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return;
    }
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再切换');
      return;
    }
    _updateState(() {
      _selectedAiTarget = target;
      _selectedAiAssetLabels = Set.unmodifiable(assetLabels);
      _hasSelectedProductTarget = true;
    });
    _chatController.setContext(AiChatContext.product);
  }

  void _clearProductAiTarget() {
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再取消');
      return;
    }
    _updateState(() {
      _selectedAiTarget = AiEditTarget.productCategory;
      _selectedAiAssetLabels = const {};
      _hasSelectedProductTarget = false;
    });
  }

  void _selectOtherAiTarget(AiEditTarget target, Set<String> assetLabels) {
    if (target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return;
    }
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再切换');
      return;
    }
    _updateState(() {
      _selectedOtherAiTarget = target;
      _selectedOtherAiAssetLabels = Set.unmodifiable(assetLabels);
      _activeEditorTab = 1;
      _hasSelectedOtherTarget = true;
    });
    _chatController.setContext(AiChatContext.other);
  }

  void _clearOtherAiTarget() {
    if (_isAiSending) {
      _showMessage('AI 正在处理当前编辑范围，请完成后再取消');
      return;
    }
    _updateState(() {
      _selectedOtherAiTarget = AiEditTarget.services;
      _selectedOtherAiAssetLabels = const {};
      _hasSelectedOtherTarget = false;
    });
  }

  Widget _buildChatPanel({bool drawer = false}) {
    return AiChatPanel(
      controller: _chatController,
      onOptimize: _handleOptimization,
      onRequest: _requestAiChat,
      selectedTarget: _selectedAiTarget,
      selectedAssetLabels: _selectedAiAssetLabels,
      selectedOtherTarget: _selectedOtherAiTarget,
      selectedOtherAssetLabels: _selectedOtherAiAssetLabels,
      hasProductMaterials:
          _hasProductMaterials ||
          _isAnalysisComplete ||
          widget.draftName != null,
      hasSelectedProductTarget: _hasSelectedProductTarget,
      hasSelectedOtherTarget: _hasSelectedOtherTarget,
      drawer: drawer,
      onClose: drawer
          ? () => _scaffoldKey.currentState?.closeEndDrawer()
          : null,
    );
  }

  void _setMaterialAvailability(bool available) {
    if (_hasProductMaterials == available) return;
    _updateState(() => _hasProductMaterials = available);
  }

  void _handleMaterialProductChanged(String productLabel) {
    _updateState(_invalidateGeneration);
    _showMessage('已切换到 $productLabel，请重新生成商品信息');
  }

  void _handleMaterialProductsChanged(List<MaterialProductSummary> products) {
    final unchanged =
        products.length == _materialProducts.length &&
        Iterable<int>.generate(products.length).every((index) {
          final current = products[index];
          final previous = _materialProducts[index];
          return current.label == previous.label &&
              current.materialCount == previous.materialCount &&
              current.active == previous.active &&
              current.generationStatus == previous.generationStatus;
        });
    if (unchanged) return;
    _updateState(() => _materialProducts = List.unmodifiable(products));
  }

  Widget _buildProductRail() {
    return _ProductListRail(
      products: _materialProducts,
      enabled: !_isAnalyzing,
      onSelect: (index) => _materialPanelKey.currentState?.selectProduct(index),
      onAdd: () => _materialPanelKey.currentState?.addProduct(),
      onRemove: (index) => _materialPanelKey.currentState?.removeProduct(index),
    );
  }

  void _setDraftContent(bool hasContent) {
    if (_hasDraftContent == hasContent) return;
    _updateState(() => _hasDraftContent = hasContent);
  }

  bool get _canSaveDraft =>
      widget.draftId != null ||
      _hasDraftContent ||
      _hasProductMaterials ||
      _isAnalysisComplete;

  void _handleAiChatChanged() {
    if (!mounted || _isAiSending == _chatController.isSending) return;
    _updateState(() => _isAiSending = _chatController.isSending);
  }

  Future<List<_PublisherModelOption>> _refreshPickerModels() async {
    await _loadModels();
    if (!mounted) return const [];
    return List.unmodifiable(_modelOptions);
  }
}
