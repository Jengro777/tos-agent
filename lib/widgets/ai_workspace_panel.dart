import 'package:material_ui/material_ui.dart';

import '../models/ai_optimization.dart';
import '../models/merchant_product.dart';
import '../models/product_media_image.dart';
import '../models/sku_spec_image.dart';
import '../l10n/app_localizations.dart';
import '../services/media/upload_types.dart';
import '../theme/app_theme.dart';
import 'other_info_tab.dart';
import 'product_info_tab.dart';
import 'ui_kit.dart';

class AiWorkspacePanel extends StatefulWidget {
  const AiWorkspacePanel({
    super.key,
    required this.desktop,
    this.initialProductName,
    this.initialProductDetail,
    this.publishLabel = '发布商品',
    required this.selectedAiTarget,
    required this.selectedAiAssetLabels,
    required this.onAiTargetSelected,
    this.hasSelectedAiTarget = true,
    this.aiControlLocked = false,
    this.onAiTargetCleared,
    required this.selectedOtherAiTarget,
    required this.selectedOtherAiAssetLabels,
    required this.onOtherAiTargetSelected,
    this.hasSelectedOtherAiTarget = true,
    this.onOtherAiTargetCleared,
    required this.activeTab,
    required this.onTabChanged,
    this.scrollController,
    required this.isAnalyzing,
    required this.isAnalysisComplete,
    this.analysisResultJson,
    required this.analysisRun,
    required this.resetRun,
    required this.optimizationRevision,
    required this.optimizationKind,
    required this.onClear,
    required this.onSaveDraft,
    this.canSaveDraft = false,
    this.onRequiredFieldsChanged,
    this.onDraftContentChanged,
    this.showPublishAction = true,
    required this.onPublish,
    required this.onMessage,
    this.productFormKey,
    this.categories = const [],
    this.brands = const [],
    this.categoryRateLoader,
    this.categorySpecificationLoader,
    this.productMediaImageGenerator,
    this.skuSpecImageGenerator,
    this.productVideoGenerator,
    this.productVideoAnalyzer,
    this.tradeForm,
  });

  final bool desktop;
  final String? initialProductName;
  final MerchantProductDetail? initialProductDetail;
  final String publishLabel;
  final AiEditTarget selectedAiTarget;
  final Set<String> selectedAiAssetLabels;
  final AiTargetSelected onAiTargetSelected;
  final bool hasSelectedAiTarget;
  final bool aiControlLocked;
  final VoidCallback? onAiTargetCleared;
  final AiEditTarget selectedOtherAiTarget;
  final Set<String> selectedOtherAiAssetLabels;
  final AiTargetSelected onOtherAiTargetSelected;
  final bool hasSelectedOtherAiTarget;
  final VoidCallback? onOtherAiTargetCleared;
  final int activeTab;
  final ValueChanged<int> onTabChanged;
  final ScrollController? scrollController;
  final bool isAnalyzing;
  final bool isAnalysisComplete;
  final String? analysisResultJson;
  final int analysisRun;
  final int resetRun;
  final int optimizationRevision;
  final AiOptimizationKind? optimizationKind;
  final VoidCallback onClear;
  final VoidCallback onSaveDraft;
  final bool canSaveDraft;
  final ValueChanged<bool>? onRequiredFieldsChanged;
  final ValueChanged<bool>? onDraftContentChanged;
  final bool showPublishAction;
  final VoidCallback onPublish;
  final ValueChanged<String> onMessage;
  final GlobalKey<ProductInfoTabState>? productFormKey;
  final List<MerchantCategory> categories;
  final List<MerchantBrand> brands;
  final Future<MerchantCategoryRate> Function(String categoryId)?
  categoryRateLoader;
  final Future<MerchantCategorySpecification?> Function(String categoryId)?
  categorySpecificationLoader;
  final Future<PickedUpload> Function(ProductMediaImageRequest request)?
  productMediaImageGenerator;
  final Future<PickedUpload> Function(SkuSpecImageRequest request)?
  skuSpecImageGenerator;
  final Future<String> Function(String prompt, String? referenceImageUrl)?
  productVideoGenerator;
  final Future<String> Function(String videoUrl)? productVideoAnalyzer;
  final int? tradeForm;

  @override
  State<AiWorkspacePanel> createState() => _AiWorkspacePanelState();
}

class _AiWorkspacePanelState extends State<AiWorkspacePanel> {
  Future<void> _confirmClear() async {
    if (widget.isAnalyzing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (context) => const _ClearGeneratedInfoDialog(),
    );
    if (confirmed == true && mounted) widget.onClear();
  }

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAiHeader(context),
          const SizedBox(height: 14),
          _buildAnalysisResult(),
          const SizedBox(height: 16),
          const AppDivider(),
          const SizedBox(height: 16),
          _buildTabs(),
          const SizedBox(height: 16),
          IndexedStack(
            index: widget.activeTab,
            alignment: Alignment.topLeft,
            children: [
              ProductInfoTab(
                key: widget.productFormKey,
                initialProductName: widget.initialProductName,
                initialProductDetail: widget.initialProductDetail,
                selectedAiTarget: widget.selectedAiTarget,
                selectedAiAssetLabels: widget.selectedAiAssetLabels,
                onAiTargetSelected: widget.onAiTargetSelected,
                hasSelectedAiTarget: widget.hasSelectedAiTarget,
                aiControlLocked: widget.aiControlLocked,
                onAiTargetCleared: widget.onAiTargetCleared,
                analysisRun: widget.analysisRun,
                optimizationRevision: widget.optimizationRevision,
                optimizationKind: widget.optimizationKind,
                isAnalysisComplete: widget.isAnalysisComplete,
                resetRun: widget.resetRun,
                onMessage: widget.onMessage,
                categories: widget.categories,
                brands: widget.brands,
                categoryRateLoader: widget.categoryRateLoader,
                categorySpecificationLoader: widget.categorySpecificationLoader,
                productMediaImageGenerator: widget.productMediaImageGenerator,
                skuSpecImageGenerator: widget.skuSpecImageGenerator,
                productVideoGenerator: widget.productVideoGenerator,
                productVideoAnalyzer: widget.productVideoAnalyzer,
                tradeForm: widget.tradeForm,
                onRequiredFieldsChanged: widget.onRequiredFieldsChanged,
                onDraftContentChanged: widget.onDraftContentChanged,
              ),
              OtherInfoTab(
                selectedAiTarget: widget.selectedOtherAiTarget,
                onAiTargetSelected: widget.onOtherAiTargetSelected,
                hasSelectedAiTarget: widget.hasSelectedOtherAiTarget,
                aiControlLocked: widget.aiControlLocked,
                onAiTargetCleared: widget.onOtherAiTargetCleared,
                resetRun: widget.resetRun,
                optimizationRevision: widget.optimizationRevision,
                optimizationKind: widget.optimizationKind,
                onMessage: widget.onMessage,
              ),
            ],
          ),
        ],
      ),
    );

    return Container(
      decoration: cardDecoration(radius: 12),
      clipBehavior: Clip.antiAlias,
      child: widget.desktop
          ? Column(
              children: [
                Expanded(
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context)
                        .copyWith(scrollbars: false),
                    child: SingleChildScrollView(
                      controller: widget.scrollController,
                      child: content,
                    ),
                  ),
                ),
                if (widget.isAnalysisComplete) _buildBottomActions(),
              ],
            )
          : Column(
              children: [
                content,
                if (widget.isAnalysisComplete) _buildBottomActions(),
              ],
            ),
    );
  }

  Widget _buildAiHeader(BuildContext context) {
    final info = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.purple100,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.memory_rounded,
            size: 21,
            color: AppColors.purple600,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('ui.ai_product_information', 'AI智能 生成产品信息'),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _StatusDot(
                    isAnalyzing: widget.isAnalyzing,
                    isComplete: widget.isAnalysisComplete,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.isAnalyzing
                        ? context.tr('ui.analyzing_materials', '正在分析素材...')
                        : widget.isAnalysisComplete
                        ? context.tr('ui.analysis_complete', '分析完成！')
                        : context.tr('ui.ready_generate', '等待开始生成'),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppButton(
          key: const Key('generated-info-clear'),
          label: context.tr('ui.clear', '清除'),
          icon: Icons.delete_sweep_outlined,
          onPressed: widget.isAnalyzing ? null : _confirmClear,
          small: true,
        ),
        AppButton(
          key: const Key('publisher-save-draft'),
          label: context.tr('ui.save_draft', '存草稿'),
          icon: Icons.save_outlined,
          onPressed: widget.canSaveDraft ? widget.onSaveDraft : null,
          variant: widget.showPublishAction
              ? AppButtonVariant.secondary
              : AppButtonVariant.primary,
          small: true,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 470) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              info,
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerRight, child: actions),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: info),
            const SizedBox(width: 12),
            actions,
          ],
        );
      },
    );
  }

  Widget _buildAnalysisResult() {
    if (widget.isAnalyzing) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.amber50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.amber200),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: AppColors.amber,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('ui.ai_reading_7bd605', 'AI 正在识别商品信息'),
                    style: const TextStyle(
                      color: AppColors.amber700,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.tr(
                      'ui.generating_validating_46f948',
                      '正在生成并校验英文商品信息',
                    ),
                    style: const TextStyle(
                      color: AppColors.amber700,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (widget.isAnalysisComplete) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.green50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 30,
                  color: AppColors.green,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('ui.ai_analysis_complete', 'AI 分析已完成'),
                        style: const TextStyle(
                          color: AppColors.green600,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr(
                          'ui.result_has_been_filled',
                          '识别结果已自动填充到下方表单中，请检查确认',
                        ),
                        style: const TextStyle(
                          color: AppColors.green600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.analysisResultJson != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 116),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: AppColors.green.withValues(alpha: 0.2),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    widget.analysisResultJson!,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      height: 1.45,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_upload_outlined,
            size: 31,
            color: AppColors.gray300,
          ),
          const SizedBox(height: 7),
          Text(
            context.tr('ui.upload_materials_fb060e', '请上传素材后点击"开始生成"'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
          const SizedBox(height: 3),
          Text(
            context.tr('ui.ai_will_identify_content', 'AI 将自动识别文案内容并分类图片'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textFaint, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      child: Row(
        children: [
          _WorkspaceTab(
            key: const Key('editor-tab-product'),
            label: context.tr('product.details', '产品信息'),
            selected: widget.activeTab == 0,
            onTap: () => widget.onTabChanged(0),
          ),
          _WorkspaceTab(
            key: const Key('editor-tab-other'),
            label: context.tr('product.other_details', '其它信息'),
            selected: widget.activeTab == 1,
            onTap: () => widget.onTabChanged(1),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions() {
    final status = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.tr('ui.status', '状态：'),
          style: const TextStyle(
            color: AppColors.gray700,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          context.tr('ui.ai_analysis_complete_review', 'AI 识别完成 · 请核对商品信息'),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      ],
    );
    final buttons = Wrap(
      spacing: 10,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      children: [
        AppButton(
          label: context.tr('common.cancel', '取消'),
          onPressed: _confirmClear,
        ),
        if (widget.showPublishAction)
          AppButton(
            label: widget.publishLabel,
            icon: Icons.check_circle_outline,
            onPressed: widget.onPublish,
            variant: AppButtonVariant.primary,
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.gray200)),
          ),
          child: constraints.maxWidth > 620
              ? Row(
                  children: [
                    Expanded(child: status),
                    const SizedBox(width: 16),
                    buttons,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [status, const SizedBox(height: 12), buttons],
                ),
        );
      },
    );
  }
}

class _ClearGeneratedInfoDialog extends StatelessWidget {
  const _ClearGeneratedInfoDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('generated-info-clear-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.delete_sweep_outlined,
                      size: 20,
                      color: AppColors.red,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'ui.clear_generated_77cb6e',
                            '确认清除生成的产品信息？',
                          ),
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(
                            'ui.generated_product_08a093',
                            '产品信息与其它信息中的生成内容将被清空，此操作不会删除已上传的产品素材。',
                          ),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('generated-info-clear-cancel'),
                    label: context.tr('common.cancel', '取消'),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('generated-info-clear-confirm'),
                    label: context.tr('ui.clear_719e', '确认清除'),
                    icon: Icons.delete_sweep_outlined,
                    onPressed: () => Navigator.of(context).pop(true),
                    variant: AppButtonVariant.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkspaceTab extends StatelessWidget {
  const _WorkspaceTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      hoverColor: AppColors.purple50,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple50 : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              width: 2,
              color: selected ? AppColors.purple : Colors.transparent,
            ),
          ),
          borderRadius: selected
              ? const BorderRadius.vertical(top: Radius.circular(8))
              : BorderRadius.zero,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.purple : AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.isAnalyzing, required this.isComplete});

  final bool isAnalyzing;
  final bool isComplete;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (widget.isAnalyzing) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAnalyzing) {
      _controller.repeat(reverse: true);
    } else {
      _controller
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isComplete
        ? AppColors.green
        : widget.isAnalyzing
        ? AppColors.amber
        : AppColors.textFaint;
    return FadeTransition(
      opacity: widget.isAnalyzing
          ? Tween<double>(begin: 0.45, end: 1).animate(_controller)
          : const AlwaysStoppedAnimation(1),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}
