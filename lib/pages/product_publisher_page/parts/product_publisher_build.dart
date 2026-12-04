part of '../product_publisher_page.dart';

extension _ProductPublisherBuild on _ProductPublisherPageState {
  Widget _buildPage(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    // The app-level navigation leaves less horizontal room for the workspace.
    final showInlineChat = screenWidth >= 1620;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      endDrawer: showInlineChat
          ? null
          : Drawer(
              width: screenWidth < 440 ? screenWidth : 400,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(),
              child: _buildChatPanel(drawer: true),
            ),
      body: Column(
        children: [
          _TopNavigation(
            title: widget.draftName == null
                ? context.tr('workspace.publish', '发布商品')
                : context.tr('workspace.edit_draft', '编辑草稿'),
            subtitle:
                widget.draftName ??
                context.tr('workspace.ai_publishing', 'AI 智能商品生成'),
            modelOptions: _modelOptions,
            modelsLoading: _isLoadingModels,
            modelsError: _modelsError,
            defaultModel: _defaultModel,
            onRefreshModels: _refreshPickerModels,
            onDefaultModelChanged: (model) {
              _updateState(() => _defaultModel = model);
              widget.onDefaultModelChanged?.call(model);
              final option = _modelOptions.firstWhere(
                (item) => item.model == model,
              );
              _showMessage(
                context.l10n.isEnglish
                    ? 'Default model changed to ${option.model} '
                          '(${context.localizeFallback(option.provider)} · '
                          '${context.localizeFallback(option.credential)})'
                    : '默认模型已切换为 ${option.model}'
                          '（${option.provider} · ${option.credential}）',
              );
            },
            onBack: widget.onBack,
            isDraft: widget.draftName != null,
            isAnalysisComplete: _isAnalysisComplete,
            canPublish: widget.draftName != null
                ? _draftDetail != null
                : _isAnalysisComplete,
            onPublish: _publish,
            activeStore: widget.activeStore,
            onOpenStoreSwitcher: widget.onOpenStoreSwitcher,
            onOpenChat: showInlineChat
                ? null
                : () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 1024;
                final isDraft = widget.draftName != null;
                if (!isDesktop) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                    child: Column(
                      children: [
                        if (!isDraft) ...[
                          SizedBox(
                            height: 620,
                            child: MaterialPanel(
                              key: _materialPanelKey,
                              desktop: false,
                              onMessage: _showMessage,
                              isAnalyzing: _isAnalyzing,
                              isAnalysisComplete: _isAnalysisComplete,
                              onAnalyze: _startAnalysis,
                              onOpenPrompt: _openPromptDialog,
                              onMaterialAvailabilityChanged:
                                  _setMaterialAvailability,
                              onProductChanged: _handleMaterialProductChanged,
                              onProductsChanged: _handleMaterialProductsChanged,
                              inputCharacterLimit: _activeInputCharacterLimit,
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: isDraft ? 820 : double.infinity,
                            ),
                            child: AiWorkspacePanel(
                              analysisResultJson: _analysisResultJson,
                              productFormKey: _productFormKey,
                              categories: _categories,
                              brands: _brands,
                              categoryRateLoader: _loadCategoryRate,
                              categorySpecificationLoader:
                                  _loadCategorySpecification,
                              productMediaImageGenerator:
                                  _generateProductMediaImage,
                              skuSpecImageGenerator: _generateSkuSpecImage,
                              productVideoGenerator: _generateProductVideo,
                              productVideoAnalyzer: _analyzeProductVideo,
                              tradeForm: widget.activeStore?.tradeForm,
                              desktop: false,
                              initialProductName: widget.draftName,
                              initialProductDetail: _draftDetail,
                              publishLabel: isDraft
                                  ? context.tr(
                                      'workspace.submit_review',
                                      '提交审核',
                                    )
                                  : context.tr('workspace.publish', '发布商品'),
                              selectedAiTarget: _selectedAiTarget,
                              selectedAiAssetLabels: _selectedAiAssetLabels,
                              onAiTargetSelected: _selectProductAiTarget,
                              hasSelectedAiTarget: _hasSelectedProductTarget,
                              aiControlLocked: _isAiSending,
                              onAiTargetCleared: _clearProductAiTarget,
                              selectedOtherAiTarget: _selectedOtherAiTarget,
                              selectedOtherAiAssetLabels:
                                  _selectedOtherAiAssetLabels,
                              onOtherAiTargetSelected: _selectOtherAiTarget,
                              hasSelectedOtherAiTarget: _hasSelectedOtherTarget,
                              onOtherAiTargetCleared: _clearOtherAiTarget,
                              activeTab: _activeEditorTab,
                              onTabChanged: (tab) {
                                _updateState(() => _activeEditorTab = tab);
                              },
                              isAnalyzing: _isAnalyzing,
                              isAnalysisComplete: _isAnalysisComplete,
                              analysisRun: _analysisRun,
                              resetRun: _resetRun,
                              optimizationRevision: _optimizationRevision,
                              optimizationKind: _optimizationKind,
                              onClear: _clearGeneratedInfo,
                              onSaveDraft: _saveDraft,
                              canSaveDraft: _canSaveDraft,
                              onDraftContentChanged: _setDraftContent,
                              showPublishAction: isDraft,
                              onPublish: _publish,
                              onMessage: _showMessage,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final horizontalPadding = constraints.maxWidth >= 1600
                    ? 24.0
                    : 16.0;
                final contentWidth = constraints.maxWidth > 1920
                    ? 1920.0
                    : constraints.maxWidth;
                final chatWidth = constraints.maxWidth >= 1700 ? 380.0 : 330.0;
                final chatSpace = showInlineChat ? chatWidth + 16 : 0.0;
                final draftWorkspaceWidth =
                    (((contentWidth - horizontalPadding * 2 - 24 - chatSpace) *
                                2 /
                                3)
                            .clamp(360.0, 900.0))
                        .toDouble();
                final desktopWorkspace = AiWorkspacePanel(
                  analysisResultJson: _analysisResultJson,
                  productFormKey: _productFormKey,
                  categories: _categories,
                  brands: _brands,
                  categoryRateLoader: _loadCategoryRate,
                  categorySpecificationLoader: _loadCategorySpecification,
                  productMediaImageGenerator: _generateProductMediaImage,
                  skuSpecImageGenerator: _generateSkuSpecImage,
                  productVideoGenerator: _generateProductVideo,
                  productVideoAnalyzer: _analyzeProductVideo,
                  tradeForm: widget.activeStore?.tradeForm,
                  desktop: true,
                  initialProductName: widget.draftName,
                  initialProductDetail: _draftDetail,
                  publishLabel: isDraft
                      ? context.tr('workspace.submit_review', '提交审核')
                      : context.tr('workspace.publish', '发布商品'),
                  selectedAiTarget: _selectedAiTarget,
                  selectedAiAssetLabels: _selectedAiAssetLabels,
                  onAiTargetSelected: _selectProductAiTarget,
                  hasSelectedAiTarget: _hasSelectedProductTarget,
                  aiControlLocked: _isAiSending,
                  onAiTargetCleared: _clearProductAiTarget,
                  selectedOtherAiTarget: _selectedOtherAiTarget,
                  selectedOtherAiAssetLabels: _selectedOtherAiAssetLabels,
                  onOtherAiTargetSelected: _selectOtherAiTarget,
                  hasSelectedOtherAiTarget: _hasSelectedOtherTarget,
                  onOtherAiTargetCleared: _clearOtherAiTarget,
                  activeTab: _activeEditorTab,
                  onTabChanged: (tab) {
                    _updateState(() => _activeEditorTab = tab);
                  },
                  scrollController: _workspaceScrollController,
                  isAnalyzing: _isAnalyzing,
                  isAnalysisComplete: _isAnalysisComplete,
                  analysisRun: _analysisRun,
                  resetRun: _resetRun,
                  optimizationRevision: _optimizationRevision,
                  optimizationKind: _optimizationKind,
                  onClear: _clearGeneratedInfo,
                  onSaveDraft: _saveDraft,
                  canSaveDraft: _canSaveDraft,
                  onDraftContentChanged: _setDraftContent,
                  showPublishAction: isDraft,
                  onPublish: _publish,
                  onMessage: _showMessage,
                );
                return Scrollbar(
                  controller: _workspaceScrollController,
                  thumbVisibility: true,
                  interactive: true,
                  thickness: 8,
                  radius: const Radius.circular(20),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: contentWidth,
                      height: constraints.maxHeight,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          22,
                          horizontalPadding,
                          20,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: isDraft
                              ? MainAxisAlignment.center
                              : MainAxisAlignment.start,
                          children: [
                            if (!isDraft) ...[
                              SizedBox(width: 148, child: _buildProductRail()),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: MaterialPanel(
                                  key: _materialPanelKey,
                                  desktop: true,
                                  onMessage: _showMessage,
                                  isAnalyzing: _isAnalyzing,
                                  isAnalysisComplete: _isAnalysisComplete,
                                  onAnalyze: _startAnalysis,
                                  onOpenPrompt: _openPromptDialog,
                                  onMaterialAvailabilityChanged:
                                      _setMaterialAvailability,
                                  onProductChanged:
                                      _handleMaterialProductChanged,
                                  onProductsChanged:
                                      _handleMaterialProductsChanged,
                                  showProductSelector: false,
                                  inputCharacterLimit:
                                      _activeInputCharacterLimit,
                                ),
                              ),
                              const SizedBox(width: 24),
                            ],
                            if (isDraft)
                              SizedBox(
                                width: draftWorkspaceWidth,
                                child: desktopWorkspace,
                              )
                            else
                              Expanded(flex: 6, child: desktopWorkspace),
                            if (showInlineChat) ...[
                              const SizedBox(width: 16),
                              SizedBox(
                                width: chatWidth,
                                child: _buildChatPanel(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
