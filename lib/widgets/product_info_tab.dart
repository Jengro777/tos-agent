import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/ai_optimization.dart';
import '../models/merchant_product.dart';
import '../services/file_upload.dart';
import '../services/upload_types.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class ProductInfoTab extends StatefulWidget {
  const ProductInfoTab({
    super.key,
    this.initialProductName,
    this.initialProductDetail,
    required this.selectedAiTarget,
    required this.selectedAiAssetLabels,
    required this.onAiTargetSelected,
    required this.analysisRun,
    required this.isAnalysisComplete,
    required this.resetRun,
    required this.optimizationRevision,
    required this.optimizationKind,
    required this.onMessage,
    this.categories = const [],
    this.brands = const [],
    this.onRequiredFieldsChanged,
  });

  final String? initialProductName;
  final MerchantProductDetail? initialProductDetail;
  final AiEditTarget selectedAiTarget;
  final Set<String> selectedAiAssetLabels;
  final AiTargetSelected onAiTargetSelected;
  final int analysisRun;
  final bool isAnalysisComplete;
  final int resetRun;
  final int optimizationRevision;
  final AiOptimizationKind? optimizationKind;
  final ValueChanged<String> onMessage;
  final List<MerchantCategory> categories;
  final List<MerchantBrand> brands;
  final ValueChanged<bool>? onRequiredFieldsChanged;

  @override
  State<ProductInfoTab> createState() => ProductInfoTabState();
}

class ProductInfoTabState extends State<ProductInfoTab> {
  static const _categoryOptions = [
    '数码产品 > 耳机 > 无线耳机',
    '数码产品 > 耳机 > 有线耳机',
    '数码产品 > 耳机 > 蓝牙耳机',
    '家居生活 > 卫浴 > 浴缸',
    '家居生活 > 卫浴 > 淋浴花洒',
    '家居生活 > 家装建材 > 卫浴',
  ];

  final _nameController = TextEditingController();
  final _titleController = TextEditingController();
  final _shelfLifeController = TextEditingController();
  final _spuController = TextEditingController();
  final _tsinController = TextEditingController();
  final _fnskuController = TextEditingController();
  final _barcodeController = TextEditingController();
  final _spec1Controller = TextEditingController();
  final _spec2Controller = TextEditingController();
  final _keywordsController = TextEditingController();
  final _bulletsController = TextEditingController();
  final _videoUrlController = TextEditingController();
  final _mediaUrlController = TextEditingController();
  final _detailUrlController = TextEditingController();

  String? _category;
  String? _brand;
  String? _origin;
  String? _salesUnit;
  int _deliveryType = 2;
  int _specMode = 1;
  int _nameLength = 0;
  int _titleLength = 0;
  PickedUpload? _video;
  final List<_SkuRow> _skuRows = [];
  final List<_AttributeRow> _attributes = [];
  final List<PickedUpload> _mediaImages = [];
  final List<PickedUpload> _detailImages = [];

  @override
  void initState() {
    super.initState();
    final initialName = widget.initialProductName?.trim();
    if (initialName != null && initialName.isNotEmpty) {
      _nameController.text = initialName;
      _nameLength = initialName.length;
    }
    _scheduleRequiredFieldsNotification();
  }

  @override
  void didUpdateWidget(covariant ProductInfoTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resetRun != oldWidget.resetRun) {
      _clearAll();
      _scheduleRequiredFieldsNotification();
    }
    if (widget.analysisRun != oldWidget.analysisRun) {
      _clearAll();
      _scheduleRequiredFieldsNotification();
    }
    if (widget.isAnalysisComplete && !oldWidget.isAnalysisComplete) {
      _applyDemoAnalysis();
      _scheduleRequiredFieldsNotification();
    }
    if (widget.optimizationRevision != oldWidget.optimizationRevision &&
        widget.optimizationKind != null) {
      _applyOptimization(widget.optimizationKind!);
    }
    if (widget.categories.isNotEmpty &&
        _category != null &&
        !_availableCategoryOptions.contains(_category)) {
      _category = null;
    }
    if (widget.brands.isNotEmpty &&
        _brand != null &&
        !_availableBrandOptions.contains(_brand)) {
      _brand = null;
    }
    final detail = widget.initialProductDetail;
    if (detail != null &&
        (!identical(detail, oldWidget.initialProductDetail) ||
            ((widget.categories != oldWidget.categories ||
                    widget.brands != oldWidget.brands) &&
                (_category == null || _brand == null)))) {
      _applyProductDetail(detail);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _titleController.dispose();
    _shelfLifeController.dispose();
    _spuController.dispose();
    _tsinController.dispose();
    _fnskuController.dispose();
    _barcodeController.dispose();
    _spec1Controller.dispose();
    _spec2Controller.dispose();
    _keywordsController.dispose();
    _bulletsController.dispose();
    _videoUrlController.dispose();
    _mediaUrlController.dispose();
    _detailUrlController.dispose();
    _disposeDynamicRows();
    super.dispose();
  }

  void _disposeDynamicRows() {
    for (final row in _skuRows) {
      row.dispose();
    }
    for (final row in _attributes) {
      row.dispose();
    }
  }

  void _clearAll() {
    _nameController.clear();
    _titleController.clear();
    _shelfLifeController.clear();
    _spuController.clear();
    _tsinController.clear();
    _fnskuController.clear();
    _barcodeController.clear();
    _spec1Controller.clear();
    _spec2Controller.clear();
    _keywordsController.clear();
    _bulletsController.clear();
    _videoUrlController.clear();
    _mediaUrlController.clear();
    _detailUrlController.clear();
    _disposeDynamicRows();
    _skuRows.clear();
    _attributes.clear();
    _mediaImages.clear();
    _detailImages.clear();
    _category = null;
    _brand = null;
    _origin = null;
    _salesUnit = null;
    _deliveryType = 2;
    _video = null;
    _specMode = 1;
    _nameLength = 0;
    _titleLength = 0;
  }

  void _applyDemoAnalysis() {
    _category = _availableCategoryOptions.first;
    _brand = _availableBrandOptions.first;
    _origin = '中国';
    _salesUnit = '个';
    _nameController.text = 'SoundMax 无线蓝牙耳机';
    _titleController.text =
        'SoundMax Wireless Bluetooth Headphones with Active Noise Cancelling, '
        '40-Hour Battery Life and Clear Calls';
    _fnskuController.text = 'FN20261102001';
    _barcodeController.text = '6901234567890';
    _keywordsController.text =
        'wireless headphones, noise cancelling, bluetooth, over ear, SoundMax';
    _bulletsController.text =
        '• Active noise cancelling blocks distracting background sound.\n'
        '• Up to 40 hours of listening time on a single charge.\n'
        '• Memory-foam ear cushions provide comfortable all-day wear.\n'
        '• Clear voice pickup for calls, meetings and online classes.\n'
        '• Foldable design and compact travel case for easy storage.';
    _specMode = 2;
    _spec1Controller.text = 'Black,White';
    _spec2Controller.text = 'Standard';
    _nameLength = _nameController.text.length;
    _titleLength = _titleController.text.length;

    _attributes.addAll([
      _AttributeRow('Material', 'ABS + Protein Leather'),
      _AttributeRow('Color', 'Black / White'),
      _AttributeRow('Connectivity', 'Bluetooth 5.3'),
    ]);

    _skuRows.addAll([
      _SkuRow('Black / Standard', '299', '500', 'SM-WH-BLK'),
      _SkuRow('White / Standard', '319', '420', 'SM-WH-WHT'),
    ]);

    _mediaImages.addAll([
      const PickedUpload(name: 'AI 白底主图', size: 0, kind: UploadKind.image),
      const PickedUpload(name: 'AI 侧面展示', size: 0, kind: UploadKind.image),
      const PickedUpload(name: 'AI 细节特写', size: 0, kind: UploadKind.image),
    ]);
    _detailImages.addAll([
      const PickedUpload(name: 'AI 尺寸说明图', size: 0, kind: UploadKind.image),
      const PickedUpload(name: 'AI 使用场景图', size: 0, kind: UploadKind.image),
    ]);
  }

  void _applyProductDetail(MerchantProductDetail detail) {
    _clearAll();
    final fallbackName = widget.initialProductName?.trim() ?? '';
    _nameController.text = detail.productName.isEmpty
        ? fallbackName
        : detail.productName;
    _titleController.text = detail.title.isEmpty
        ? _nameController.text
        : detail.title;
    _keywordsController.text = detail.keywords;
    _bulletsController.text = detail.bullets;
    _videoUrlController.text = detail.videoUrl;
    _deliveryType = detail.deliveryType;
    _origin = '中国';
    _salesUnit = '个';
    _nameLength = _nameController.text.length;
    _titleLength = _titleController.text.length;

    if (widget.categories.isNotEmpty) {
      for (final category in widget.categories) {
        if (category.id == detail.categoryId) {
          _category = category.path;
          break;
        }
      }
    }
    if (widget.brands.isNotEmpty) {
      for (final brand in widget.brands) {
        if (brand.id == detail.brandId ||
            brand.name.toLowerCase() == detail.brandId.toLowerCase()) {
          _brand = brand.name;
          break;
        }
      }
    }

    _skuRows.addAll([
      for (final sku in detail.skus)
        _SkuRow(
          sku.combination,
          _formatNumber(sku.price),
          _formatNumber(sku.stock),
          sku.code,
        ),
    ]);
    _attributes.addAll([
      for (final attribute in detail.attributes.entries)
        _AttributeRow(attribute.key, attribute.value),
    ]);
    _mediaImages.addAll([
      for (final url in detail.mediaImageUrls)
        PickedUpload(
          name: url.split('/').last,
          size: 0,
          kind: UploadKind.image,
          previewUrl: url,
        ),
    ]);
    _detailImages.addAll([
      for (final url in detail.detailImageUrls)
        PickedUpload(
          name: url.split('/').last,
          size: 0,
          kind: UploadKind.image,
          previewUrl: url,
        ),
    ]);
    _scheduleRequiredFieldsNotification();
  }

  void _applyOptimization(AiOptimizationKind kind) {
    switch (kind) {
      case AiOptimizationKind.improveProductCopy:
        _optimizeProductCopy();
      case AiOptimizationKind.optimizeProductCategory:
        _optimizeProductCategory();
      case AiOptimizationKind.optimizeProductName:
        _optimizeProductName();
      case AiOptimizationKind.optimizeKeywords:
        _optimizeKeywords();
      case AiOptimizationKind.optimizeBullets:
        _optimizeBullets();
      case AiOptimizationKind.completeProductAttributes:
        _optimizeProductAttributes();
      case AiOptimizationKind.optimizeProductImages:
      case AiOptimizationKind.optimizeDetailImages:
      case AiOptimizationKind.optimizeAllImages:
        break;
      case AiOptimizationKind.fullAudit:
        _optimizeProductCopy();
        _optimizeProductAttributes();
        _ensureDemoSkus();
      case AiOptimizationKind.optimizeLogistics:
      case AiOptimizationKind.optimizeCompliance:
        break;
    }
  }

  void _optimizeProductCopy() {
    _optimizeProductCategory();
    _optimizeProductName();
    _optimizeKeywords();
    _optimizeBullets();
  }

  void _optimizeProductCategory() {
    _category ??= _availableCategoryOptions.first;
  }

  void _optimizeProductName() {
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = 'SoundMax 无线蓝牙耳机';
    }
    if (_titleController.text.trim().isEmpty) {
      _titleController.text =
          'SoundMax Wireless Bluetooth Headphones with Active Noise '
          'Cancelling, 40-Hour Battery Life | Premium Everyday Performance';
    } else if (!_titleController.text.contains('Premium Everyday')) {
      _titleController.text =
          '${_titleController.text.trim()} | Premium Everyday Performance';
    }
    _nameLength = _nameController.text.length;
    _titleLength = _titleController.text.length;
  }

  void _optimizeKeywords() {
    final currentKeywords = _keywordsController.text.trim();
    final optimizedKeywords =
        'wireless headphones, noise cancelling, Bluetooth 5.3, '
        'long battery life, comfortable fit, SoundMax';
    if (currentKeywords.isEmpty) {
      _keywordsController.text = optimizedKeywords;
    } else if (!currentKeywords.contains('long battery life')) {
      _keywordsController.text = '$currentKeywords, long battery life';
    }
  }

  void _optimizeBullets() {
    if (_bulletsController.text.trim().isEmpty) {
      _bulletsController.text =
          '• Active noise cancelling removes distracting background sound.\n'
          '• Up to 40 hours of listening time on a single charge.\n'
          '• Memory-foam cushions provide comfortable all-day wear.\n'
          '• Clear voice pickup keeps calls and meetings intelligible.\n'
          '• Foldable design and travel case make storage easy.';
    } else if (!_bulletsController.text.contains('travel case')) {
      _bulletsController.text =
          '${_bulletsController.text.trim()}\n'
          '• Foldable design and travel case make storage easy.';
    }
  }

  void _optimizeProductAttributes() {
    _ensureAttribute('Material', 'ABS + Protein Leather');
    _ensureAttribute('Color', 'Black / White');
    _ensureAttribute('Connectivity', 'Bluetooth 5.3');
    _ensureAttribute('Package Contents', 'Headphones, charging cable, case');
  }

  void _ensureAttribute(String name, String value) {
    final exists = _attributes.any(
      (row) =>
          row.nameController.text.trim().toLowerCase() == name.toLowerCase(),
    );
    if (!exists) _attributes.add(_AttributeRow(name, value));
  }

  void _ensureDemoSkus() {
    if (_skuRows.isNotEmpty) return;
    _specMode = 2;
    _spec1Controller.text = 'Black,White';
    _spec2Controller.text = 'Standard';
    _skuRows.addAll([
      _SkuRow('Black / Standard', '299', '500', 'SM-WH-BLK'),
      _SkuRow('White / Standard', '319', '420', 'SM-WH-WHT'),
    ]);
  }

  void _generateSkus() {
    final first = _splitSpecs(_spec1Controller.text);
    final second = _splitSpecs(_spec2Controller.text);
    if (first.isEmpty || (_specMode == 2 && second.isEmpty)) {
      widget.onMessage('请先输入规格值，多个值用逗号分隔');
      return;
    }

    final combinations = <String>[];
    if (_specMode == 1) {
      combinations.addAll(first);
    } else {
      for (final a in first) {
        for (final b in second) {
          combinations.add('$a / $b');
        }
      }
    }

    for (final row in _skuRows) {
      row.dispose();
    }
    setState(() {
      _skuRows
        ..clear()
        ..addAll(
          combinations.indexed.map((entry) {
            final index = entry.$1 + 1;
            return _SkuRow(
              entry.$2,
              index == 1 ? '299' : '319',
              index == 1 ? '500' : '420',
              'SKU-${index.toString().padLeft(3, '0')}',
            );
          }),
        );
    });
    widget.onMessage('已生成 ${combinations.length} 个 SKU');
    _notifyRequiredFields();
  }

  List<String> _splitSpecs(String text) {
    return text
        .split(RegExp(r'[,，]'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
  }

  ProductFormSnapshot toPublishSnapshot() {
    return ProductFormSnapshot(
      productName: _nameController.text.trim(),
      title: _titleController.text.trim(),
      deliveryType: _deliveryType,
      categoryPath: _category ?? '',
      brandName: _brand ?? '',
      videoUrl: _videoUrlController.text.trim(),
      keywords: _keywordsController.text.trim(),
      bullets: _bulletsController.text.trim(),
      skus: [
        for (final row in _skuRows)
          MerchantSkuDraft(
            combination: row.combinationController.text.trim(),
            price: double.tryParse(row.priceController.text.trim()) ?? 0,
            stock: double.tryParse(row.stockController.text.trim()) ?? 0,
            code: row.codeController.text.trim(),
          ),
      ],
      attributes: {
        for (final attribute in _attributes)
          if (attribute.nameController.text.trim().isNotEmpty)
            attribute.nameController.text.trim(): attribute.valueController.text
                .trim(),
      },
      mediaImageUrls: [
        for (final image in _mediaImages)
          if (image.previewUrl?.trim().isNotEmpty == true)
            image.previewUrl!.trim(),
      ],
      detailImageUrls: [
        for (final image in _detailImages)
          if (image.previewUrl?.trim().isNotEmpty == true)
            image.previewUrl!.trim(),
      ],
    );
  }

  void _addSkuRow() {
    setState(() {
      final index = _skuRows.length + 1;
      _skuRows.add(
        _SkuRow(
          _specMode == 2 ? '规格1 / 规格2' : '规格 $index',
          '',
          '',
          'SKU-${index.toString().padLeft(3, '0')}',
        ),
      );
    });
    _notifyRequiredFields();
  }

  void _removeSkuRow(_SkuRow row) {
    setState(() {
      _skuRows.remove(row);
      row.dispose();
    });
    _notifyRequiredFields();
  }

  void _addAttribute() {
    setState(() => _attributes.add(_AttributeRow('', '')));
  }

  void _removeAttribute(_AttributeRow row) {
    setState(() {
      _attributes.remove(row);
      row.dispose();
    });
  }

  List<double> get _validPrices {
    return _skuRows
        .map((row) => double.tryParse(row.priceController.text) ?? 0)
        .where((value) => value > 0)
        .toList();
  }

  double get _stockTotal {
    return _skuRows.fold(
      0,
      (total, row) => total + (double.tryParse(row.stockController.text) ?? 0),
    );
  }

  bool get _requiredFieldsComplete {
    return _nameController.text.trim().isNotEmpty &&
        _validPrices.isNotEmpty &&
        _salesUnit != null;
  }

  void _notifyRequiredFields() {
    if (!mounted) return;
    widget.onRequiredFieldsChanged?.call(_requiredFieldsComplete);
  }

  void _scheduleRequiredFieldsNotification() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyRequiredFields();
    });
  }

  String get _priceText {
    final prices = _validPrices;
    if (prices.isEmpty) return '由 SKU 价格自动计算';
    final min = prices.reduce((a, b) => a < b ? a : b);
    final max = prices.reduce((a, b) => a > b ? a : b);
    return min == max
        ? '¥${_formatNumber(min)}'
        : '¥${_formatNumber(min)} - ¥${_formatNumber(max)}';
  }

  String _formatNumber(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
  }

  Future<void> _pickVideo() async {
    final files = await pickUploadFiles(allowVideo: true);
    if (!mounted || files.isEmpty) return;
    setState(() => _video = files.first);
    _videoUrlController.text = files.first.name;
  }

  Future<void> _pickMediaImages() async {
    final files = await pickUploadFiles(imagesOnly: true);
    if (!mounted || files.isEmpty) return;
    setState(() => _mediaImages.addAll(files));
    widget.onMessage('已添加 ${files.length} 张轮播图');
  }

  Future<void> _pickDetailImages() async {
    final files = await pickUploadFiles(imagesOnly: true);
    if (!mounted || files.isEmpty) return;
    setState(() => _detailImages.addAll(files));
    widget.onMessage('已添加 ${files.length} 张详情图');
  }

  void _addMediaUrl() {
    final value = _mediaUrlController.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _mediaImages.add(
        PickedUpload(
          name: '网络图片',
          size: 0,
          kind: UploadKind.image,
          previewUrl: value,
        ),
      );
      _mediaUrlController.clear();
    });
  }

  void _addDetailUrl() {
    final value = _detailUrlController.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _detailImages.add(
        PickedUpload(
          name: '网络图片',
          size: 0,
          kind: UploadKind.image,
          previewUrl: value,
        ),
      );
      _detailUrlController.clear();
    });
  }

  void _addDetailSlots() {
    setState(() {
      for (var i = 0; i < 3; i++) {
        _detailImages.add(
          PickedUpload(
            name: '新 ${_detailImages.length + 1}',
            size: 0,
            kind: UploadKind.image,
          ),
        );
      }
      _detailUrlController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAiTargetBar(),
        const SizedBox(height: 12),
        _buildDeliveryTypeCard(),
        _buildCategoryCard(),
        _buildNameCard(),
        _buildEssentialsCard(),
        _buildCodeCard(),
        _buildSkuCard(),
        _buildAttributesCard(),
        _buildKeywordsCard(),
        _buildBulletsCard(),
        _buildMediaCard(),
        _buildDetailCard(),
      ],
    );
  }

  Widget _buildAiTargetBar() {
    final target = widget.selectedAiTarget;
    return Container(
      key: const Key('ai-target-toolbar'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.purple50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE9D5FF)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: AppColors.purple600,
              ),
              const SizedBox(width: 7),
              const Text(
                'AI 编辑范围',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PopupMenuButton<AiEditTarget>(
                  key: const Key('ai-target-menu'),
                  tooltip: '选择 AI 编辑范围',
                  initialValue: target,
                  onSelected: (target) {
                    widget.onAiTargetSelected(target, const {});
                  },
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  itemBuilder: (context) => [
                    for (final option in AiEditTarget.values)
                      if (option != AiEditTarget.productInfo &&
                          option != AiEditTarget.otherInfo)
                        PopupMenuItem(
                          key: Key('ai-target-option-${option.name}'),
                          value: option,
                          child: Row(
                            children: [
                              Expanded(child: Text(option.label)),
                              if (option == target)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: AppColors.purple600,
                                ),
                            ],
                          ),
                        ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          target.label,
                          key: const Key('selected-ai-target-label'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.purple700,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: AppColors.purple600,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
          final actions = Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _TargetShortcut(
                label: '所有图片',
                selected: target == AiEditTarget.allImages,
                onTap: () =>
                    widget.onAiTargetSelected(AiEditTarget.allImages, const {}),
              ),
            ],
          );
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 8), actions],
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
      ),
    );
  }

  bool _isAiTarget(AiEditTarget target) => widget.selectedAiTarget == target;

  bool _isAiAssetSelected(AiEditTarget target, String assetLabel) {
    return widget.selectedAiTarget == target &&
        widget.selectedAiAssetLabels.contains(assetLabel);
  }

  void _selectAiTarget(AiEditTarget target, [Set<String>? assetLabels]) {
    widget.onAiTargetSelected(target, assetLabels ?? const {});
  }

  void _toggleAiAsset(AiEditTarget target, String assetLabel) {
    final labels = widget.selectedAiTarget == target
        ? {...widget.selectedAiAssetLabels}
        : <String>{};
    if (!labels.add(assetLabel)) labels.remove(assetLabel);
    widget.onAiTargetSelected(target, labels);
  }

  Widget _buildDeliveryTypeCard() {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            size: 18,
            color: AppColors.purple,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '配送模式',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  '选择该商品的履约方式，默认使用 FBT',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 10),
                ),
              ],
            ),
          ),
          _SpecModeButton(
            key: const Key('delivery-type-fbt'),
            label: 'FBT',
            selected: _deliveryType == 2,
            onTap: () => setState(() => _deliveryType = 2),
          ),
          const SizedBox(width: 8),
          _SpecModeButton(
            key: const Key('delivery-type-fbm'),
            label: 'FBM',
            selected: _deliveryType == 1,
            onTap: () => setState(() => _deliveryType = 1),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.productCategory),
      onTap: () => _selectAiTarget(AiEditTarget.productCategory),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '商品分类',
            icon: Icons.folder_open_outlined,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-category'),
              selected: _isAiTarget(AiEditTarget.productCategory),
              onTap: () => _selectAiTarget(AiEditTarget.productCategory),
            ),
          ),
          const FieldLabel('选择分类', required: true),
          AppSelect<String>(
            value: _category,
            hint: '请选择商品分类',
            items: [
              for (final item in _availableCategoryOptions)
                DropdownMenuItem(value: item, child: Text(item)),
            ],
            onChanged: (value) => setState(() => _category = value),
          ),
          if (_category != null) ...[
            const SizedBox(height: 12),
            InlineHint(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _CategoryMetric(
                        label: '佣金比例',
                        value: _category!.startsWith('数码') ? '2.5%' : '3.0%',
                      ),
                    ),
                    Expanded(
                      child: _CategoryMetric(
                        label: '仓储费',
                        value: _category!.startsWith('数码')
                            ? '0.5元/件/天'
                            : '0.5元/件/天',
                      ),
                    ),
                    Expanded(
                      child: const _CategoryMetric(label: '保质期必填', value: '否'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNameCard() {
    return AppCard(
      key: const Key('ai-target-name-title'),
      selected: _isAiTarget(AiEditTarget.productName),
      onTap: () => _selectAiTarget(AiEditTarget.productName),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldLabel(
            '产品名称(简短题)',
            required: true,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-name'),
              selected: _isAiTarget(AiEditTarget.productName),
              onTap: () => _selectAiTarget(AiEditTarget.productName),
            ),
          ),
          AppTextField(
            key: const Key('product-name-input'),
            controller: _nameController,
            hint: '例: iPhone 15 Pro',
            inputFormatters: [LengthLimitingTextInputFormatter(20)],
            suffixText: '$_nameLength/20',
            onChanged: (value) {
              setState(() => _nameLength = value.length);
              _notifyRequiredFields();
            },
          ),
          const SizedBox(height: 16),
          const FieldLabel('Title(销售标题)', required: true),
          SizedBox(
            height: 80,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AppTextField(
                    key: const Key('product-title-input'),
                    controller: _titleController,
                    hint: '销售用完整标题',
                    maxLines: 3,
                    height: 80,
                    inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                    onChanged: (value) {
                      setState(() => _titleLength = value.length);
                    },
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 8,
                  child: Text(
                    '$_titleLength/1000',
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEssentialsCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.essentials),
      onTap: () => _selectAiTarget(AiEditTarget.essentials),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '基础信息',
            icon: Icons.info_outline_rounded,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-essentials'),
              selected: _isAiTarget(AiEditTarget.essentials),
              onTap: () => _selectAiTarget(AiEditTarget.essentials),
            ),
          ),
          ResponsiveFieldGrid(
            children: [
              _labeledField(
                '品牌',
                AppSelect<String>(
                  value: _brand,
                  hint: '请选择品牌',
                  items: [
                    for (final brand in _availableBrandOptions)
                      DropdownMenuItem(value: brand, child: Text(brand)),
                  ],
                  onChanged: (value) => setState(() => _brand = value),
                ),
                required: true,
              ),
              _labeledField(
                '原产地',
                AppSelect<String>(
                  value: _origin,
                  hint: '请选择',
                  items: const [
                    DropdownMenuItem(value: '中国', child: Text('中国')),
                    DropdownMenuItem(value: '美国', child: Text('美国')),
                    DropdownMenuItem(value: '日本', child: Text('日本')),
                  ],
                  onChanged: (value) => setState(() => _origin = value),
                ),
              ),
              _labeledField(
                '售价 ￥',
                _ComputedField(
                  text: _priceText,
                  icon: Icons.calculate_outlined,
                ),
                required: true,
              ),
              _labeledField(
                '销售单位',
                AppSelect<String>(
                  value: _salesUnit,
                  hint: '请选择',
                  items: const [
                    DropdownMenuItem(value: '个', child: Text('个')),
                    DropdownMenuItem(value: '件', child: Text('件')),
                    DropdownMenuItem(value: '套', child: Text('套')),
                  ],
                  onChanged: (value) {
                    setState(() => _salesUnit = value);
                    _notifyRequiredFields();
                  },
                ),
                required: true,
              ),
              _labeledField(
                '保质期 (天)',
                AppTextField(
                  controller: _shelfLifeController,
                  keyboardType: TextInputType.number,
                ),
              ),
              _labeledField(
                '库存数量',
                _ComputedField(
                  text: _stockTotal == 0
                      ? '由 SKU 库存自动计算'
                      : _formatNumber(_stockTotal),
                  icon: Icons.calculate_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCodeCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.codes),
      onTap: () => _selectAiTarget(AiEditTarget.codes),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '编码信息',
            icon: Icons.qr_code_2_rounded,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '(可选)',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12),
                ),
                const SizedBox(width: 8),
                AiEditTargetButton(
                  key: const Key('ai-select-product-codes'),
                  selected: _isAiTarget(AiEditTarget.codes),
                  onTap: () => _selectAiTarget(AiEditTarget.codes),
                ),
              ],
            ),
          ),
          const FieldLabel('SPU组合码(可重复)'),
          AppTextField(
            controller: _spuController,
            hint: '例: 相同SPU的SKU会组合在一起在前台展示',
          ),
          const HelpText('编码一致的SKU在详情页组合展示，默认根据配置规则展示其中一个SKU'),
          const SizedBox(height: 12),
          ResponsiveFieldGrid(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('TSIN 编码(唯一)'),
                  AppTextField(
                    controller: _tsinController,
                    hint: '自动生成',
                    readOnly: true,
                  ),
                  const HelpText('保存时自动生成，不可编辑'),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('FNSKU 编码(唯一)'),
                  AppTextField(
                    controller: _fnskuController,
                    hint: '例: FN20240525001',
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const FieldLabel('条码'),
          AppTextField(
            controller: _barcodeController,
            hint: '例: 6901234567890',
          ),
        ],
      ),
    );
  }

  Widget _buildSkuCard() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppCard(
          borderColor: AppColors.purple100,
          selected: _isAiTarget(AiEditTarget.skus),
          onTap: () => _selectAiTarget(AiEditTarget.skus),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                '多SKU规格设置',
                icon: Icons.layers_outlined,
                trailing: AiEditTargetButton(
                  key: const Key('ai-select-product-skus'),
                  selected: _isAiTarget(AiEditTarget.skus),
                  onTap: () => _selectAiTarget(AiEditTarget.skus),
                ),
              ),
              Row(
                children: [
                  const Text(
                    '规格模式：',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _SpecModeButton(
                    label: '单规格',
                    selected: _specMode == 1,
                    onTap: () => setState(() => _specMode = 1),
                  ),
                  const SizedBox(width: 8),
                  _SpecModeButton(
                    label: '双规格',
                    selected: _specMode == 2,
                    onTap: () => setState(() => _specMode = 2),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final fields = [
                    _buildSpecField(1),
                    if (_specMode == 2) _buildSpecField(2),
                  ];
                  if (fields.length == 2 && constraints.maxWidth >= 520) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: fields[0]),
                        const SizedBox(width: 16),
                        Expanded(child: fields[1]),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < fields.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        fields[i],
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              _SkuTable(
                rows: _skuRows,
                specMode: _specMode,
                stockRequired: _deliveryType == 1,
                onRemove: _removeSkuRow,
                onChanged: () {
                  setState(() {});
                  _notifyRequiredFields();
                },
              ),
              const SizedBox(height: 16),
              const AppDivider(color: AppColors.gray100),
              const SizedBox(height: 12),
              Row(
                children: [
                  AppButton(
                    label: '添加规格组合',
                    icon: Icons.add_rounded,
                    onPressed: _addSkuRow,
                    variant: AppButtonVariant.soft,
                    small: true,
                  ),
                  const Spacer(),
                  Text.rich(
                    TextSpan(
                      text: '共 ',
                      children: [
                        TextSpan(
                          text: '${_skuRows.length}',
                          style: const TextStyle(
                            color: AppColors.gray700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const TextSpan(text: ' 个 SKU'),
                      ],
                    ),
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
        Positioned(
          top: -10,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.purple50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '核心功能',
              style: TextStyle(
                color: AppColors.purple600,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSpecField(int index) {
    final controller = index == 1 ? _spec1Controller : _spec2Controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel('规格$index', required: true),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: controller,
                hint: index == 1 ? '用逗号分隔，如: 黑色,白色,红色' : '用逗号分隔，如: S,M,L',
                onSubmitted: (_) => _generateSkus(),
              ),
            ),
            const SizedBox(width: 8),
            AppButton(
              label: '生成',
              onPressed: _generateSkus,
              variant: AppButtonVariant.outline,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAttributesCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.attributes),
      onTap: () => _selectAiTarget(AiEditTarget.attributes),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '其他属性',
            icon: Icons.list_alt_rounded,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '(可选)',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12),
                ),
                const SizedBox(width: 8),
                AiEditTargetButton(
                  key: const Key('ai-select-product-attributes'),
                  selected: _isAiTarget(AiEditTarget.attributes),
                  onTap: () => _selectAiTarget(AiEditTarget.attributes),
                ),
              ],
            ),
          ),
          for (final row in _attributes) ...[
            _AttributeEditor(row: row, onDelete: () => _removeAttribute(row)),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 2),
          DashedBorderBox(
            color: const Color(0xFFC4B5FD),
            onTap: _addAttribute,
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: 16, color: AppColors.purple600),
                SizedBox(width: 4),
                Text(
                  '添加其他属性',
                  style: TextStyle(color: AppColors.purple600, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeywordsCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.keywords),
      onTap: () => _selectAiTarget(AiEditTarget.keywords),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '搜索关键字',
            icon: Icons.search_rounded,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-keywords'),
              selected: _isAiTarget(AiEditTarget.keywords),
              onTap: () => _selectAiTarget(AiEditTarget.keywords),
            ),
          ),
          const FieldLabel('多个关键字用逗号分隔'),
          AppTextField(
            controller: _keywordsController,
            hint: '多个关键字用逗号分隔',
            maxLines: 3,
            height: 64,
          ),
        ],
      ),
    );
  }

  Widget _buildBulletsCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.bullets),
      onTap: () => _selectAiTarget(AiEditTarget.bullets),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '五点描述',
            icon: Icons.check_circle_outline_rounded,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-bullets'),
              selected: _isAiTarget(AiEditTarget.bullets),
              onTap: () => _selectAiTarget(AiEditTarget.bullets),
            ),
          ),
          AppTextField(
            controller: _bulletsController,
            hint: '第一点描述\n第二点描述\n第三点描述\n第四点描述\n第五点描述',
            maxLines: 8,
            height: 160,
          ),
        ],
      ),
    );
  }

  Widget _buildMediaCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.media),
      onTap: () => _selectAiTarget(AiEditTarget.media),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '媒体资源',
            icon: Icons.perm_media_outlined,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-media'),
              selected: _isAiTarget(AiEditTarget.media),
              onTap: () => _selectAiTarget(AiEditTarget.media),
            ),
          ),
          FieldLabel(
            '视频',
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-video'),
              selected: _isAiTarget(AiEditTarget.productVideo),
              onTap: () => _selectAiTarget(AiEditTarget.productVideo),
            ),
          ),
          _AiAssetSelectionFrame(
            key: const Key('ai-target-product-video'),
            selected: _isAiTarget(AiEditTarget.productVideo),
            onTap: () => _selectAiTarget(AiEditTarget.productVideo),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final upload = _VideoUploadTile(
                  uploaded: _video,
                  onTap: _pickVideo,
                );
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Text(
                          '或输入视频链接',
                          style: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AppTextField(
                            controller: _videoUrlController,
                            hint: 'https://...',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const InlineHint(
                      children: [
                        Text('1. 尺寸：可上传 1:1 或 16:9 比例视频', style: _helpStyle),
                        Text('2. 时长：≤60s，建议30s以内', style: _helpStyle),
                        Text('3. 大小：建议10MB以内', style: _helpStyle),
                        Text('4. 格式：RMVB、AVI、MP4', style: _helpStyle),
                      ],
                    ),
                  ],
                );

                if (constraints.maxWidth < 560) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(alignment: Alignment.centerLeft, child: upload),
                      const SizedBox(height: 12),
                      details,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    upload,
                    const SizedBox(width: 16),
                    Expanded(child: details),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          const AppDivider(color: AppColors.gray100),
          const SizedBox(height: 16),
          FieldLabel(
            '图片',
            required: true,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-product-images'),
              selected: _isAiTarget(AiEditTarget.productImages),
              onTap: () => _selectAiTarget(AiEditTarget.productImages),
            ),
          ),
          _AiAssetSelectionFrame(
            key: const Key('ai-target-product-images'),
            selected: _isAiTarget(AiEditTarget.productImages),
            onTap: () => _selectAiTarget(AiEditTarget.productImages),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var index = 0; index < _mediaImages.length; index++)
                      _MediaThumbnail(
                        key: Key('ai-media-image-$index'),
                        image: _mediaImages[index],
                        size: 96,
                        selected: _isAiAssetSelected(
                          AiEditTarget.productImages,
                          '第 ${index + 1} 张（${_mediaImages[index].name}）',
                        ),
                        onSelect: () {
                          _toggleAiAsset(
                            AiEditTarget.productImages,
                            '第 ${index + 1} 张（${_mediaImages[index].name}）',
                          );
                        },
                        onRemove: () {
                          setState(() => _mediaImages.removeAt(index));
                        },
                      ),
                    _AddImageTile(size: 96, onTap: _pickMediaImages),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        key: const Key('product-media-url-input'),
                        controller: _mediaUrlController,
                        hint: '或输入图片链接，按回车添加',
                        onSubmitted: (_) => _addMediaUrl(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      key: const Key('product-media-add-url'),
                      label: '添加',
                      onPressed: _addMediaUrl,
                      variant: AppButtonVariant.soft,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const InlineHint(
                  children: [
                    Text(
                      '1. 单张大小不超过10MB，支持 jpg、png、gif、webp',
                      style: _helpStyle,
                    ),
                    Text(
                      '2. 图片尺寸：最小800x800px，最大1300x1300px，分辨率最好达到720dpi，不超过20张',
                      style: _helpStyle,
                    ),
                    Text('3. 图片要求：无边框、无文字、无水印', style: _helpStyle),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailCard() {
    return AppCard(
      selected: _isAiTarget(AiEditTarget.detailImages),
      onTap: () => _selectAiTarget(AiEditTarget.detailImages),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '详情图',
            icon: Icons.grid_view_rounded,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '(拖拽缩略图可排序)',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 12),
                ),
                const SizedBox(width: 8),
                AiEditTargetButton(
                  key: const Key('ai-select-product-detail-images'),
                  selected: _isAiTarget(AiEditTarget.detailImages),
                  onTap: () => _selectAiTarget(AiEditTarget.detailImages),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < _detailImages.length; i++)
                _DetailThumbnail(
                  key: Key('ai-detail-image-$i'),
                  image: _detailImages[i],
                  index: i + 1,
                  selected: _isAiAssetSelected(
                    AiEditTarget.detailImages,
                    '第 ${i + 1} 张（${_detailImages[i].name}）',
                  ),
                  onSelect: () {
                    _toggleAiAsset(
                      AiEditTarget.detailImages,
                      '第 ${i + 1} 张（${_detailImages[i].name}）',
                    );
                  },
                  onRemove: () {
                    setState(() => _detailImages.removeAt(i));
                  },
                ),
              _AddImageTile(size: 96, onTap: _pickDetailImages),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: '添加详情图',
              icon: Icons.add_rounded,
              onPressed: _addDetailSlots,
              variant: AppButtonVariant.outline,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _detailUrlController,
                  hint: '或输入图片链接，按回车添加',
                  onSubmitted: (_) => _addDetailUrl(),
                ),
              ),
              const SizedBox(width: 8),
              AppButton(
                label: '添加',
                onPressed: _addDetailUrl,
                variant: AppButtonVariant.soft,
              ),
            ],
          ),
          if (_detailImages.isNotEmpty) ...[
            const SizedBox(height: 18),
            for (var i = 0; i < _detailImages.length; i++) ...[
              if (i > 0) const SizedBox(height: 18),
              _DetailPreview(
                key: Key('ai-detail-preview-$i'),
                image: _detailImages[i],
                selected: _isAiAssetSelected(
                  AiEditTarget.detailImages,
                  '第 ${i + 1} 张（${_detailImages[i].name}）',
                ),
                onSelect: () {
                  _toggleAiAsset(
                    AiEditTarget.detailImages,
                    '第 ${i + 1} 张（${_detailImages[i].name}）',
                  );
                },
              ),
              const SizedBox(height: 5),
              Center(
                child: Text(
                  '— 第 ${i + 1} 张 —',
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 10),
          const InlineHint(
            children: [
              Text('1. 单张大小不超过10MB，支持 jpg、png、gif、webp', style: _helpStyle),
              Text(
                '2. 图片尺寸：最小800x800px，最大1300x1300px，分辨率最好达到720dpi，不超过50张',
                style: _helpStyle,
              ),
              Text('3. 图片要求：无边框、无文字、无水印', style: _helpStyle),
            ],
          ),
        ],
      ),
    );
  }

  Widget _labeledField(String label, Widget child, {bool required = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, required: required),
        child,
      ],
    );
  }

  List<String> get _availableCategoryOptions {
    if (widget.categories.isEmpty) return _categoryOptions;
    return widget.categories.map((category) => category.path).toList();
  }

  List<String> get _availableBrandOptions {
    if (widget.brands.isEmpty) {
      return const ['SoundMax', 'Apple', 'Samsung', '无品牌'];
    }
    final brands = widget.brands.map((brand) => brand.name).toList();
    if (!brands.contains('无品牌')) brands.add('无品牌');
    return brands;
  }
}

const _helpStyle = TextStyle(
  color: AppColors.textFaint,
  fontSize: 11,
  height: 1.45,
);

class _TargetShortcut extends StatelessWidget {
  const _TargetShortcut({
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
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFFC4B5FD) : AppColors.gray200,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.purple700 : AppColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _AiAssetSelectionFrame extends StatelessWidget {
  const _AiAssetSelectionFrame({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected ? AppColors.purple50.withValues(alpha: 0.42) : null,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.purple : AppColors.gray100,
              width: selected ? 1.3 : 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _CategoryMetric extends StatelessWidget {
  const _CategoryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF059669),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ComputedField extends StatelessWidget {
  const _ComputedField({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 13, color: AppColors.purple),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: AppColors.textFaint, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecModeButton extends StatelessWidget {
  const _SpecModeButton({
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
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple600 : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.purple600 : AppColors.gray300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SkuRow {
  _SkuRow(String combination, String price, String stock, String code)
    : combinationController = TextEditingController(text: combination),
      priceController = TextEditingController(text: price),
      stockController = TextEditingController(text: stock),
      codeController = TextEditingController(text: code);

  final TextEditingController combinationController;
  final TextEditingController priceController;
  final TextEditingController stockController;
  final TextEditingController codeController;

  void dispose() {
    combinationController.dispose();
    priceController.dispose();
    stockController.dispose();
    codeController.dispose();
  }
}

class _SkuTable extends StatelessWidget {
  const _SkuTable({
    required this.rows,
    required this.specMode,
    required this.stockRequired,
    required this.onRemove,
    required this.onChanged,
  });

  final List<_SkuRow> rows;
  final int specMode;
  final bool stockRequired;
  final ValueChanged<_SkuRow> onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    const widths = [120.0, 92.0, 82.0, 132.0, 48.0];
    const labels = ['规格组合', '价格 (￥)', '库存', 'SKU编码', '操作'];
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.gray200),
        borderRadius: BorderRadius.circular(7),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: widths.reduce((a, b) => a + b),
          child: Column(
            children: [
              Container(
                color: AppColors.gray50,
                child: Row(
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      SizedBox(
                        width: widths[i],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: FieldLabel(
                            labels[i],
                            required: switch (i) {
                              0 || 1 => true,
                              2 => stockRequired,
                              _ => false,
                            },
                            small: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (rows.isEmpty)
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const Expanded(
                        child: Center(
                          child: Text(
                            '输入规格后生成 SKU',
                            style: TextStyle(
                              color: AppColors.textFaint,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              for (final row in rows)
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: AppColors.softBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      _SkuCell(
                        width: widths[0],
                        controller: row.combinationController,
                        hint: specMode == 2 ? '规格1 / 规格2' : '例: 黑色',
                      ),
                      _SkuCell(
                        width: widths[1],
                        controller: row.priceController,
                        onChanged: onChanged,
                      ),
                      _SkuCell(
                        width: widths[2],
                        controller: row.stockController,
                        onChanged: onChanged,
                      ),
                      _SkuCell(
                        width: widths[3],
                        controller: row.codeController,
                      ),
                      SizedBox(
                        width: widths[4],
                        child: IconButton(
                          onPressed: () => onRemove(row),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                          ),
                          color: AppColors.textFaint,
                          hoverColor: const Color(0xFFFEE2E2),
                          tooltip: '删除',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkuCell extends StatelessWidget {
  const _SkuCell({
    required this.width,
    required this.controller,
    this.hint,
    this.onChanged,
  });

  final double width;
  final TextEditingController controller;
  final String? hint;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: TextField(
          controller: controller,
          onChanged: (_) => onChanged?.call(),
          style: const TextStyle(color: AppColors.gray700, fontSize: 11.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: AppColors.textFaint,
              fontSize: 10.5,
            ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: AppColors.purple),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttributeRow {
  _AttributeRow(String name, String value)
    : nameController = TextEditingController(text: name),
      valueController = TextEditingController(text: value);

  final TextEditingController nameController;
  final TextEditingController valueController;

  void dispose() {
    nameController.dispose();
    valueController.dispose();
  }
}

class _AttributeEditor extends StatelessWidget {
  const _AttributeEditor({required this.row, required this.onDelete});

  final _AttributeRow row;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('属性名称'),
              AppTextField(
                controller: row.nameController,
                hint: 'Attribute name',
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('属性值'),
              AppTextField(
                controller: row.valueController,
                hint: 'Attribute value',
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 58,
          child: AppButton(label: '删除', onPressed: onDelete, small: true),
        ),
      ],
    );
  }
}

class _VideoUploadTile extends StatelessWidget {
  const _VideoUploadTile({required this.uploaded, required this.onTap});

  final PickedUpload? uploaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DashedBorderBox(
      onTap: onTap,
      radius: 8,
      color: uploaded == null ? AppColors.gray300 : AppColors.purple,
      child: SizedBox(
        width: 128,
        height: 128,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              uploaded == null
                  ? Icons.play_circle_outline_rounded
                  : Icons.movie_creation_outlined,
              size: 26,
              color: uploaded == null ? AppColors.textFaint : AppColors.purple,
            ),
            const SizedBox(height: 4),
            Text(
              uploaded?.name ?? '点击上传视频',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddImageTile extends StatelessWidget {
  const _AddImageTile({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DashedBorderBox(
      onTap: onTap,
      radius: 8,
      color: AppColors.gray300,
      child: SizedBox(
        width: size,
        height: size,
        child: const Icon(
          Icons.add_rounded,
          size: 18,
          color: AppColors.textFaint,
        ),
      ),
    );
  }
}

class _MediaThumbnail extends StatelessWidget {
  const _MediaThumbnail({
    super.key,
    required this.image,
    required this.size,
    required this.selected,
    required this.onSelect,
    required this.onRemove,
  });

  final PickedUpload image;
  final double size;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: size,
          height: size,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.purple : Colors.transparent,
              width: selected ? 2 : 1,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: _ImageSurface(image: image, small: false),
                ),
              ),
              if (selected)
                Positioned(
                  left: 4,
                  top: 4,
                  child: Container(
                    width: 19,
                    height: 19,
                    decoration: const BoxDecoration(
                      color: AppColors.purple600,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
              Positioned(
                top: 4,
                right: 4,
                child: InkWell(
                  onTap: onRemove,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Color(0x22000000), blurRadius: 4),
                      ],
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 13,
                      color: AppColors.textMuted,
                    ),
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

class _DetailThumbnail extends StatelessWidget {
  const _DetailThumbnail({
    super.key,
    required this.image,
    required this.index,
    required this.selected,
    required this.onSelect,
    required this.onRemove,
  });

  final PickedUpload image;
  final int index;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 80,
          height: 80,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.purple : Colors.transparent,
              width: selected ? 2 : 1,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                    ),
                    child: _ImageSurface(image: image, small: true),
                  ),
                ),
              ),
              if (selected)
                Positioned(
                  left: 2,
                  bottom: 2,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: const BoxDecoration(
                      color: AppColors.purple600,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
              Positioned(
                left: 2,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(
                    Icons.drag_indicator_rounded,
                    size: 10,
                    color: Colors.white,
                  ),
                ),
              ),
              Positioned(
                right: 2,
                top: 2,
                child: InkWell(
                  onTap: onRemove,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 3,
                left: 7,
                right: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '第$index张',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      height: 1.1,
                    ),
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

class _DetailPreview extends StatelessWidget {
  const _DetailPreview({
    super.key,
    required this.image,
    required this.selected,
    required this.onSelect,
  });

  final PickedUpload image;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: selected ? AppColors.purple50 : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.purple : Colors.transparent,
              width: selected ? 2 : 1,
            ),
          ),
          child: Stack(
            children: [
              AspectRatio(
                aspectRatio: 1.65,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: _ImageSurface(image: image, small: false),
                ),
              ),
              if (selected)
                Positioned(
                  left: 9,
                  top: 9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.purple600,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'AI 已选中',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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

class _ImageSurface extends StatelessWidget {
  const _ImageSurface({required this.image, required this.small});

  final PickedUpload image;
  final bool small;

  @override
  Widget build(BuildContext context) {
    if (image.bytes != null) {
      return Image.memory(
        image.bytes!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _PlaceholderImage(label: image.name, small: small),
      );
    }
    if (image.previewUrl != null && image.previewUrl!.isNotEmpty) {
      return Image.network(
        image.previewUrl!,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _PlaceholderImage(label: image.name, small: small),
      );
    }
    return _PlaceholderImage(label: image.name, small: small);
  }
}

class _PlaceholderImage extends StatelessWidget {
  const _PlaceholderImage({required this.label, required this.small});

  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF1F5F9), Color(0xFFE2E8F0)],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_outlined,
            size: small ? 20 : 28,
            color: AppColors.textFaint,
          ),
          if (!small) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 10,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
