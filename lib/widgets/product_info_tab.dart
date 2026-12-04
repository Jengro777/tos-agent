import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/ai_optimization.dart';
import '../models/merchant_product.dart';
import '../models/product_media_image.dart';
import '../l10n/app_localizations.dart';
import '../models/sku_spec_image.dart';
import '../services/media/file_upload.dart';
import '../services/media/upload_types.dart';
import '../theme/app_theme.dart';
import 'category_picker_dialog.dart';
import 'ui_kit.dart';

enum _RequiredProductField {
  category('商品分类'),
  productName('产品名称'),
  title('销售标题'),
  brand('品牌'),
  price('价格'),
  salesUnit('销售单位'),
  specName('规格名称'),
  skuCombination('规格组合'),
  stock('库存'),
  productImage('商品图片'),
  specImage('规格图片');

  const _RequiredProductField(this.label);

  final String label;

  Key marker([Object? qualifier]) {
    final suffix = qualifier == null ? '' : '-$qualifier';
    return ValueKey('required-product-$name$suffix');
  }
}

const _draftRequiredFields = <_RequiredProductField>{
  _RequiredProductField.productName,
  _RequiredProductField.price,
  _RequiredProductField.salesUnit,
  _RequiredProductField.specName,
  _RequiredProductField.skuCombination,
  _RequiredProductField.specImage,
};

class ProductInfoTab extends StatefulWidget {
  const ProductInfoTab({
    super.key,
    this.initialProductName,
    this.initialProductDetail,
    required this.selectedAiTarget,
    required this.selectedAiAssetLabels,
    required this.onAiTargetSelected,
    this.hasSelectedAiTarget = true,
    this.aiControlLocked = false,
    this.onAiTargetCleared,
    required this.analysisRun,
    required this.isAnalysisComplete,
    required this.resetRun,
    required this.optimizationRevision,
    required this.optimizationKind,
    required this.onMessage,
    this.categories = const [],
    this.brands = const [],
    this.categoryRateLoader,
    this.categorySpecificationLoader,
    this.productMediaImageGenerator,
    this.skuSpecImageGenerator,
    this.productVideoGenerator,
    this.productVideoAnalyzer,
    this.tradeForm,
    this.onRequiredFieldsChanged,
    this.onDraftContentChanged,
  });

  final String? initialProductName;
  final MerchantProductDetail? initialProductDetail;
  final AiEditTarget selectedAiTarget;
  final Set<String> selectedAiAssetLabels;
  final AiTargetSelected onAiTargetSelected;
  final bool hasSelectedAiTarget;
  final bool aiControlLocked;
  final VoidCallback? onAiTargetCleared;
  final int analysisRun;
  final bool isAnalysisComplete;
  final int resetRun;
  final int optimizationRevision;
  final AiOptimizationKind? optimizationKind;
  final ValueChanged<String> onMessage;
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
  final ValueChanged<bool>? onRequiredFieldsChanged;
  final ValueChanged<bool>? onDraftContentChanged;

  @override
  State<ProductInfoTab> createState() => ProductInfoTabState();
}

class ProductInfoTabState extends State<ProductInfoTab> {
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
  MerchantCategoryRate? _categoryRate;
  bool _isLoadingCategoryRate = false;
  bool _categoryRateFailed = false;
  int _categoryRateRequest = 0;
  MerchantCategorySpecification? _categorySpecification;
  bool _categorySpecificationLoaded = false;
  bool _isLoadingCategorySpecification = false;
  bool _categorySpecificationFailed = false;
  int _categorySpecificationRequest = 0;
  bool _specName1Bound = false;
  bool _specName2Bound = false;
  String? _brand = '无';
  String? _origin;
  String? _salesUnit = 'PCS';
  int _deliveryType = 2;
  int _specMode = 1;
  int _nameLength = 0;
  int _titleLength = 0;
  PickedUpload? _video;
  final List<_SkuRow> _skuRows = [];
  final List<_AttributeRow> _attributes = [];
  final List<PickedUpload> _mediaImages = [];
  final List<PickedUpload> _detailImages = [];
  final Set<_SkuRow> _generatingSkuImages = {};
  bool _isGeneratingCarouselImage = false;
  bool _isGeneratingDetailImage = false;
  bool _isGeneratingVideo = false;
  bool _isAnalyzingVideo = false;

  @override
  void initState() {
    super.initState();
    final initialName = widget.initialProductName?.trim();
    if (initialName != null && initialName.isNotEmpty) {
      _nameController.text = initialName;
      _nameLength = initialName.length;
    }
    final detail = widget.initialProductDetail;
    if (detail != null) _applyProductDetail(detail);
    _scheduleCategoryRateLoad();
    _scheduleCategorySpecificationLoad();
    _scheduleRequiredFieldsNotification();
  }

  @override
  void didUpdateWidget(covariant ProductInfoTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resetRun != oldWidget.resetRun) {
      _clearAll();
      _scheduleRequiredFieldsNotification();
    }
    if (_category != null && !_availableCategoryOptions.contains(_category)) {
      _category = null;
      _categoryRate = null;
      _isLoadingCategoryRate = false;
      _categoryRateFailed = false;
      _categorySpecification = null;
      _categorySpecificationLoaded = false;
      _isLoadingCategorySpecification = false;
      _categorySpecificationFailed = false;
      _categorySpecificationRequest++;
      if (_specName1Bound) _spec1Controller.clear();
      if (_specName2Bound) _spec2Controller.clear();
      _specName1Bound = false;
      _specName2Bound = false;
    }
    if (_brand != null && !_availableBrandOptions.contains(_brand)) {
      _brand = '无';
    }
    final detail = widget.initialProductDetail;
    if (detail != null &&
        (!identical(detail, oldWidget.initialProductDetail) ||
            ((widget.categories != oldWidget.categories ||
                    widget.brands != oldWidget.brands) &&
                (_category == null || _brand == null || _brand == '无')))) {
      _applyProductDetail(detail);
    }
    _scheduleCategoryRateLoad();
    _scheduleCategorySpecificationLoad();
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
    _categoryRate = null;
    _isLoadingCategoryRate = false;
    _categoryRateFailed = false;
    _categoryRateRequest++;
    _categorySpecification = null;
    _categorySpecificationLoaded = false;
    _isLoadingCategorySpecification = false;
    _categorySpecificationFailed = false;
    _categorySpecificationRequest++;
    _specName1Bound = false;
    _specName2Bound = false;
    _brand = '无';
    _origin = null;
    _salesUnit = 'PCS';
    _deliveryType = 2;
    _video = null;
    _specMode = 1;
    _nameLength = 0;
    _titleLength = 0;
    _generatingSkuImages.clear();
  }

  void applyGeneratedProduct(ProductFormSnapshot product) {
    setState(() => _populateProduct(product));
    _scheduleCategoryRateLoad();
    _scheduleCategorySpecificationLoad();
    _scheduleRequiredFieldsNotification();
  }

  Set<String> applyAiChanges(List<AiChatChange> changes) {
    final applied = <String>{};
    var categoryChanged = false;
    setState(() {
      for (final change in changes) {
        switch (change.field) {
          case 'product_name':
            _nameController.text = change.after;
            _nameLength = change.after.length;
            applied.add(change.field);
            break;
          case 'title':
            _titleController.text = change.after;
            _titleLength = change.after.length;
            applied.add(change.field);
            break;
          case 'category':
            final category = _findCategory(change.after);
            if (category == null) break;
            _category = category.path;
            _categoryRate = null;
            _isLoadingCategoryRate = false;
            _categoryRateFailed = false;
            _categorySpecification = null;
            _categorySpecificationLoaded = false;
            _isLoadingCategorySpecification = false;
            _categorySpecificationFailed = false;
            _categorySpecificationRequest++;
            if (_specName1Bound) _spec1Controller.clear();
            if (_specName2Bound) _spec2Controller.clear();
            _specName1Bound = false;
            _specName2Bound = false;
            categoryChanged = true;
            applied.add(change.field);
            break;
          case 'brand':
            final brand = widget.brands
                .where(
                  (item) =>
                      item.name.toLowerCase() == change.after.toLowerCase(),
                )
                .firstOrNull;
            if (brand == null) break;
            _brand = brand.name;
            applied.add(change.field);
            break;
          case 'keywords':
            _keywordsController.text = change.after;
            applied.add(change.field);
            break;
          case 'bullets':
            _bulletsController.text = change.after;
            applied.add(change.field);
            break;
          case 'spu_code':
            _spuController.text = change.after;
            applied.add(change.field);
            break;
          case 'tsin_code':
            _tsinController.text = change.after;
            applied.add(change.field);
            break;
          case 'fnsku_code':
            _fnskuController.text = change.after;
            applied.add(change.field);
            break;
          case 'barcode':
            _barcodeController.text = change.after;
            applied.add(change.field);
            break;
          case 'spec_name':
            _spec1Controller.text = change.after;
            applied.add(change.field);
            break;
          case 'secondary_spec_name':
            _spec2Controller.text = change.after;
            applied.add(change.field);
            break;
        }
      }
    });
    if (categoryChanged) {
      _scheduleCategoryRateLoad();
      _scheduleCategorySpecificationLoad();
    }
    if (applied.isNotEmpty) _scheduleRequiredFieldsNotification();
    return applied;
  }

  void retainSourceVideo(PickedUpload upload, {String? publicUrl}) {
    final url = publicUrl?.trim() ?? '';
    setState(() {
      _video = upload;
      _videoUrlController.text = url.isNotEmpty
          ? url
          : upload.previewUrl?.startsWith('https://') == true
          ? upload.previewUrl!
          : upload.name;
    });
  }

  void _applyProductDetail(MerchantProductDetail detail) {
    String categoryPath = '';
    String brandName = '';
    for (final category in widget.categories) {
      if (category.id == detail.categoryId) {
        categoryPath = category.path;
        break;
      }
    }
    for (final brand in widget.brands) {
      if (brand.id == detail.brandId ||
          brand.name.toLowerCase() == detail.brandId.toLowerCase()) {
        brandName = brand.name;
        break;
      }
    }
    final fallbackName = widget.initialProductName?.trim() ?? '';
    final name = detail.productName.isEmpty ? fallbackName : detail.productName;
    _populateProduct(
      ProductFormSnapshot(
        productName: name,
        title: detail.title.isEmpty ? name : detail.title,
        deliveryType: detail.deliveryType,
        categoryPath: categoryPath,
        brandName: brandName,
        videoUrl: detail.videoUrl,
        keywords: detail.keywords,
        bullets: detail.bullets,
        skus: detail.skus,
        attributes: detail.attributes,
        mediaImageUrls: detail.mediaImageUrls,
        detailImageUrls: detail.detailImageUrls,
      ),
    );
    _scheduleCategoryRateLoad();
    _scheduleCategorySpecificationLoad();
    _scheduleRequiredFieldsNotification();
  }

  void _populateProduct(ProductFormSnapshot product) {
    _clearAll();
    _nameController.text = product.productName;
    _titleController.text = product.title;
    _keywordsController.text = product.keywords;
    _bulletsController.text = product.bullets;
    _videoUrlController.text = product.videoUrl;
    _spuController.text = product.spuCode;
    _tsinController.text = product.tsinCode;
    _fnskuController.text = product.fnskuCode;
    _barcodeController.text = product.barcode;
    _deliveryType = product.deliveryType;
    _nameLength = _nameController.text.length;
    _titleLength = _titleController.text.length;
    if (_availableCategoryOptions.contains(product.categoryPath)) {
      _category = product.categoryPath;
    }
    if (_availableBrandOptions.contains(product.brandName)) {
      _brand = product.brandName;
    }

    final secondSpecs = <String>{};
    for (final sku in product.skus) {
      final parts = sku.combination.split(' / ');
      if (parts.length > 1) {
        secondSpecs.add(parts.skip(1).join(' / ').trim());
      }
      _skuRows.add(
        _SkuRow(
          sku.combination,
          sku.price > 0 ? _formatNumber(sku.price) : '',
          _formatNumber(sku.stock),
          sku.code,
          picture: sku.picture.isEmpty ? null : _remoteImage(sku.picture),
        ),
      );
    }
    _specMode = secondSpecs.isEmpty ? 1 : 2;
    _spec1Controller.text = product.specName.trim();
    _spec2Controller.text = product.secondarySpecName.trim();
    _specName1Bound = false;
    _specName2Bound = false;
    _attributes.addAll([
      for (final attribute in product.attributes.entries)
        _AttributeRow(attribute.key, attribute.value),
    ]);
    _mediaImages.addAll([
      for (final url in product.mediaImageUrls) _remoteImage(url),
    ]);
    _detailImages.addAll([
      for (final url in product.detailImageUrls) _remoteImage(url),
    ]);
  }

  PickedUpload _remoteImage(String url) => PickedUpload(
    name: Uri.tryParse(url)?.pathSegments.lastOrNull ?? url,
    size: 0,
    kind: UploadKind.image,
    previewUrl: url,
  );

  ProductFormSnapshot toPublishSnapshot({
    MerchantCategorySpecification? categorySpecification,
    List<String>? uploadedSkuImageUrls,
  }) {
    final specification = categorySpecification ?? _categorySpecification;
    final activeRows = _activeSkuRows;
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
        for (var index = 0; index < activeRows.length; index++)
          MerchantSkuDraft(
            combination: activeRows[index].combination,
            price:
                double.tryParse(
                  activeRows[index].priceController.text.trim(),
                ) ??
                0,
            stock:
                double.tryParse(
                  activeRows[index].stockController.text.trim(),
                ) ??
                0,
            code: activeRows[index].codeController.text.trim(),
            picture:
                uploadedSkuImageUrls != null &&
                    index < uploadedSkuImageUrls.length &&
                    uploadedSkuImageUrls[index].trim().isNotEmpty
                ? uploadedSkuImageUrls[index].trim()
                : activeRows[index].picture?.previewUrl?.trim() ?? '',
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
      specName: _spec1Controller.text.trim().isEmpty
          ? specification?.name ?? '规格'
          : _spec1Controller.text.trim(),
      secondarySpecName: _spec2Controller.text.trim(),
      specificationCount: _specMode,
      specImageRequired: specification?.imageRequired ?? false,
      spuCode: _spuController.text.trim(),
      tsinCode: _tsinController.text.trim(),
      fnskuCode: _fnskuController.text.trim(),
      barcode: _barcodeController.text.trim(),
    );
  }

  List<PickedUpload?> get skuSpecImages => [
    for (final row in _activeSkuRows) row.picture,
  ];

  void _addSkuRow() {
    if (_spec1Controller.text.trim().isEmpty ||
        (_specMode == 2 && _spec2Controller.text.trim().isEmpty)) {
      widget.onMessage('请先填写规格名称');
      return;
    }
    setState(() {
      final index = _skuRows.length + 1;
      _skuRows.add(
        _SkuRow('', '', '', 'SKU-${index.toString().padLeft(3, '0')}'),
      );
    });
    _notifyRequiredFields();
  }

  void _toggleSkuDeleted(_SkuRow row) {
    setState(() {
      row.isDeleted = !row.isDeleted;
    });
    widget.onMessage(row.isDeleted ? '已标记删除，可随时恢复' : '已恢复该 SKU');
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
    return _activeSkuRows
        .map((row) => double.tryParse(row.priceController.text) ?? 0)
        .where((value) => value > 0)
        .toList();
  }

  double get _stockTotal {
    return _activeSkuRows.fold(
      0,
      (total, row) => total + (double.tryParse(row.stockController.text) ?? 0),
    );
  }

  bool get _requiredFieldsComplete =>
      _missingRequiredFields(fields: _draftRequiredFields).isEmpty;

  bool get _hasDraftContent {
    final hasTextField = [
      _nameController,
      _titleController,
      _shelfLifeController,
      _spuController,
      _tsinController,
      _fnskuController,
      _barcodeController,
      _spec1Controller,
      _spec2Controller,
      _keywordsController,
      _bulletsController,
      _videoUrlController,
    ].any((controller) => controller.text.trim().isNotEmpty);
    return hasTextField ||
        _category != null ||
        (_brand != null && _brand != '无') ||
        _origin != null ||
        _video != null ||
        _mediaImages.isNotEmpty ||
        _detailImages.isNotEmpty ||
        _attributes.any(
          (row) =>
              row.nameController.text.trim().isNotEmpty ||
              row.valueController.text.trim().isNotEmpty,
        ) ||
        _activeSkuRows.any(
          (row) =>
              row.combination.trim().isNotEmpty ||
              row.priceController.text.trim().isNotEmpty ||
              row.stockController.text.trim().isNotEmpty ||
              row.codeController.text.trim().isNotEmpty ||
              row.picture != null,
        );
  }

  List<String> get _videoGenerationMissingFields => _missingRequiredFields();

  List<String> _missingRequiredFields({
    Iterable<_RequiredProductField>? fields,
  }) {
    return [
      for (final field in fields ?? _RequiredProductField.values)
        if (_isRequiredProductFieldApplicable(field) &&
            !_isRequiredProductFieldComplete(field))
          field.label,
    ];
  }

  bool _isRequiredProductFieldApplicable(_RequiredProductField field) {
    final activeRows = _activeSkuRows;
    return switch (field) {
      _RequiredProductField.stock => _deliveryType == 1,
      _RequiredProductField.specImage =>
        _categorySpecification?.imageRequired == true && activeRows.isNotEmpty,
      _ => true,
    };
  }

  bool _isRequiredProductFieldComplete(_RequiredProductField field) {
    final activeRows = _activeSkuRows;
    return switch (field) {
      _RequiredProductField.category => _category != null,
      _RequiredProductField.productName =>
        _nameController.text.trim().isNotEmpty,
      _RequiredProductField.title => _titleController.text.trim().isNotEmpty,
      _RequiredProductField.brand => _brand != null,
      _RequiredProductField.price =>
        activeRows.isNotEmpty &&
            activeRows.every((row) {
              final price = double.tryParse(row.priceController.text.trim());
              return price != null && price.isFinite && price > 0;
            }),
      _RequiredProductField.salesUnit => _salesUnit == 'PCS',
      _RequiredProductField.specName =>
        _spec1Controller.text.trim().isNotEmpty &&
            (_specMode == 1 || _spec2Controller.text.trim().isNotEmpty),
      _RequiredProductField.skuCombination =>
        activeRows.isNotEmpty && activeRows.every(_hasValidSkuCombination),
      _RequiredProductField.stock =>
        activeRows.isNotEmpty &&
            activeRows.every((row) {
              final stock = double.tryParse(row.stockController.text.trim());
              return stock != null && stock.isFinite && stock >= 0;
            }),
      _RequiredProductField.productImage => _mediaImages.isNotEmpty,
      _RequiredProductField.specImage =>
        activeRows.isNotEmpty && activeRows.every((row) => row.picture != null),
    };
  }

  bool _hasValidSkuCombination(_SkuRow row) {
    final parts = _combinationValues(row.combination);
    return parts.length == _specMode;
  }

  List<String> _combinationValues(String value) {
    return value
        .split(RegExp(r'\s*/\s*'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  void _notifyRequiredFields() {
    if (!mounted) return;
    widget.onRequiredFieldsChanged?.call(_requiredFieldsComplete);
    widget.onDraftContentChanged?.call(_hasDraftContent);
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
    if (!value.isFinite) return '';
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

  Future<void> _generateVideo() async {
    if (!_isAiTarget(AiEditTarget.productVideo)) {
      widget.onMessage('请先选择“商品视频”AI 编辑范围，再生成视频');
      return;
    }
    final missingFields = _videoGenerationMissingFields;
    if (missingFields.isNotEmpty) {
      widget.onMessage('请先完善以下必填项再生成视频：${missingFields.join('、')}');
      return;
    }
    final generator = widget.productVideoGenerator;
    if (generator == null || _isGeneratingVideo) {
      if (generator == null) widget.onMessage('AI 视频生成尚未配置，请先上传视频');
      return;
    }
    final prompt = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.46),
      builder: (context) =>
          _VideoGenerationDialog(productName: _nameController.text.trim()),
    );
    if (!mounted || prompt == null || prompt.trim().isEmpty) return;
    final referenceImageUrl = _mediaImages
        .map((image) => image.previewUrl)
        .whereType<String>()
        .where((url) => url.startsWith('https://'))
        .firstOrNull;
    setState(() => _isGeneratingVideo = true);
    try {
      final videoUrl = await generator(prompt.trim(), referenceImageUrl);
      if (!mounted) return;
      setState(() {
        _isGeneratingVideo = false;
        _videoUrlController.text = videoUrl;
      });
      widget.onMessage('AI 视频已生成，已填入视频链接');
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _isGeneratingVideo = false);
      widget.onMessage(error.toString());
    }
  }

  Future<void> _analyzeVideo() async {
    final analyzer = widget.productVideoAnalyzer;
    if (analyzer == null || _isAnalyzingVideo) {
      if (analyzer == null) widget.onMessage('AI 视频理解尚未配置');
      return;
    }
    final videoUrl = _videoUrlController.text.trim();
    final uri = Uri.tryParse(videoUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      widget.onMessage('请先填写可公开访问的 HTTPS 视频链接');
      return;
    }
    setState(() => _isAnalyzingVideo = true);
    try {
      final analysis = await analyzer(videoUrl);
      if (!mounted) return;
      setState(() => _isAnalyzingVideo = false);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.tr('ui.ai_video_analysis', 'AI 视频理解')),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 440),
            child: SingleChildScrollView(child: SelectableText(analysis)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.tr('common.close', '关闭')),
            ),
          ],
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _isAnalyzingVideo = false);
      widget.onMessage(error.toString());
    }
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

  Future<void> _generateProductMediaImage(ProductMediaImageKind kind) async {
    final generator = widget.productMediaImageGenerator;
    if (generator == null) {
      widget.onMessage('AI 商品图片生成尚未配置，请先上传图片');
      return;
    }
    final productName = _nameController.text.trim();
    if (productName.isEmpty) {
      widget.onMessage('请先完成商品名称，再生成${kind.label}');
      return;
    }
    final category = _category;
    if (category == null) {
      widget.onMessage('请先匹配平台分类，再生成${kind.label}');
      return;
    }
    final target = kind == ProductMediaImageKind.carousel
        ? _mediaImages
        : _detailImages;
    if ((kind == ProductMediaImageKind.carousel && target.length >= 20) ||
        (kind == ProductMediaImageKind.detail && target.length >= 7)) {
      widget.onMessage('${kind.label}数量已达平台上限');
      return;
    }
    if (_isGeneratingCarouselImage || _isGeneratingDetailImage) return;
    setState(() {
      if (kind == ProductMediaImageKind.carousel) {
        _isGeneratingCarouselImage = true;
      } else {
        _isGeneratingDetailImage = true;
      }
    });
    try {
      final references = kind == ProductMediaImageKind.carousel
          ? _mediaImages
          : [..._mediaImages, ..._detailImages];
      final image = await generator(
        ProductMediaImageRequest(
          productName: productName,
          categoryPath: category,
          kind: kind,
          referenceImageUrls: [
            for (final item in references)
              if (item.previewUrl?.startsWith('https://') == true)
                item.previewUrl!,
          ],
          referenceUpload: references.firstOrNull,
        ),
      );
      if (!mounted) return;
      setState(() => target.add(image));
      widget.onMessage('AI 已生成一张${kind.label}');
      _notifyRequiredFields();
    } on Object catch (error) {
      if (mounted) widget.onMessage('${kind.label}生成失败：$error');
    } finally {
      if (mounted) {
        setState(() {
          if (kind == ProductMediaImageKind.carousel) {
            _isGeneratingCarouselImage = false;
          } else {
            _isGeneratingDetailImage = false;
          }
        });
      }
    }
  }

  Future<void> _pickSkuImage(_SkuRow row) async {
    final files = await pickUploadFiles(imagesOnly: true);
    if (!mounted || files.isEmpty) return;
    setState(() => _setSkuImage(row, files.first));
    widget.onMessage('已添加规格图');
    _notifyRequiredFields();
  }

  Future<void> _generateSkuImage(_SkuRow row) async {
    final generator = widget.skuSpecImageGenerator;
    if (generator == null) {
      widget.onMessage('AI 图片生成尚未配置，请先上传规格图');
      return;
    }
    final value = _firstSpecValue(row.combination);
    if (value.isEmpty) {
      widget.onMessage('请先填写规格组合，再生成规格图');
      return;
    }
    final category = _category;
    if (category == null) {
      widget.onMessage('请先匹配平台分类');
      return;
    }
    setState(() => _generatingSkuImages.add(row));
    try {
      final image = await generator(
        SkuSpecImageRequest(
          productName: _nameController.text.trim(),
          categoryPath: category,
          specName: _spec1Controller.text.trim().isEmpty
              ? _categorySpecification?.name ?? '规格'
              : _spec1Controller.text.trim(),
          specValue: value,
          skuCode: row.codeController.text.trim(),
          referenceImageUrls: [
            for (final item in _mediaImages)
              if (item.previewUrl?.startsWith('https://') == true)
                item.previewUrl!,
          ],
          referenceUpload: _mediaImages.firstOrNull,
        ),
      );
      if (!mounted || !_skuRows.contains(row)) return;
      setState(() => _setSkuImage(row, image));
      widget.onMessage('AI 已生成「$value」规格图');
      _notifyRequiredFields();
    } on Object catch (error) {
      if (mounted) widget.onMessage('规格图生成失败：$error');
    } finally {
      if (mounted) setState(() => _generatingSkuImages.remove(row));
    }
  }

  void _setSkuImage(_SkuRow row, PickedUpload? image) {
    final value = _firstSpecValue(row.combination);
    for (final candidate in _skuRows) {
      if (identical(candidate, row) ||
          (value.isNotEmpty &&
              _firstSpecValue(candidate.combination) == value)) {
        candidate.picture = image;
      }
    }
  }

  void _clearSkuImage(_SkuRow row) {
    setState(() => _setSkuImage(row, null));
    _notifyRequiredFields();
  }

  Future<void> _batchSetSkuPrice() async {
    await _batchSetSkuValue(
      title: '批量设置价格',
      fieldLabel: '统一价格 (￥)',
      hint: '请输入大于 0 的价格',
      confirmKey: const Key('batch-sku-price-confirm'),
      onApply: (value) {
        if (value <= 0) {
          widget.onMessage('批量价格必须大于 0');
          return false;
        }
        for (final row in _activeSkuRows) {
          row.priceController.text = _formatNumber(value);
        }
        return true;
      },
    );
  }

  Future<void> _batchSetSkuStock() async {
    await _batchSetSkuValue(
      title: '批量设置库存',
      fieldLabel: '统一库存',
      hint: '请输入不小于 0 的库存',
      confirmKey: const Key('batch-sku-stock-confirm'),
      onApply: (value) {
        if (value < 0) {
          widget.onMessage('批量库存不能小于 0');
          return false;
        }
        for (final row in _activeSkuRows) {
          row.stockController.text = _formatNumber(value);
        }
        return true;
      },
    );
  }

  Future<void> _batchSetSkuValue({
    required String title,
    required String fieldLabel,
    required String hint,
    required Key confirmKey,
    required bool Function(double value) onApply,
  }) async {
    final activeRows = _activeSkuRows;
    if (activeRows.isEmpty) {
      widget.onMessage('请先添加或恢复 SKU');
      return;
    }
    final rawValue = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.38),
      builder: (context) => _BatchSkuValueDialog(
        title: title,
        fieldLabel: fieldLabel,
        hint: hint,
        confirmKey: confirmKey,
      ),
    );
    if (rawValue == null || !mounted) return;
    final value = double.tryParse(rawValue);
    if (value == null || !value.isFinite) {
      widget.onMessage('请输入有效数字');
      return;
    }
    if (!onApply(value)) return;
    setState(() {});
    _notifyRequiredFields();
    widget.onMessage('已批量更新 ${activeRows.length} 个 SKU');
  }

  List<_SkuRow> get _activeSkuRows => [
    for (final row in _skuRows)
      if (!row.isDeleted) row,
  ];

  String _firstSpecValue(String combination) {
    return combination.split(RegExp(r'\s*/\s*')).first.trim();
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
              Text(
                context.tr('ui.ai_edit_scope', 'AI 编辑范围'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PopupMenuButton<AiEditTarget>(
                  key: const Key('ai-target-menu'),
                  tooltip: context.tr('ui.select_ai_edit_scope', '选择 AI 编辑范围'),
                  initialValue: target,
                  onSelected: _selectAiTarget,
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
                              Expanded(
                                child: Text(
                                  context.localizeFallback(option.label),
                                ),
                              ),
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
                          context.localizeFallback(target.label),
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
                label: context.tr('ui.all_images', '所有图片'),
                selected: target == AiEditTarget.allImages,
                onTap: () => _selectAiTarget(AiEditTarget.allImages),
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

  bool _isAiTarget(AiEditTarget target) =>
      widget.hasSelectedAiTarget && widget.selectedAiTarget == target;

  bool _isAiAssetSelected(AiEditTarget target, String assetLabel) {
    return _isAiTarget(target) &&
        widget.selectedAiAssetLabels.contains(assetLabel);
  }

  void _selectAiTarget(AiEditTarget target, [Set<String>? assetLabels]) {
    if (widget.aiControlLocked) {
      widget.onMessage('AI 正在处理当前编辑范围，请完成后再切换或取消');
      return;
    }
    if (_isAiTarget(target)) {
      widget.onAiTargetCleared?.call();
      return;
    }
    widget.onAiTargetSelected(target, assetLabels ?? const {});
  }

  void _toggleAiAsset(AiEditTarget target, String assetLabel) {
    if (widget.aiControlLocked) {
      widget.onMessage('AI 正在处理当前编辑范围，请完成后再调整图片范围');
      return;
    }
    final labels = _isAiTarget(target)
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('ui.fulfillment', '配送模式'),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('ui.choose_how_3a44b2', '选择该商品的履约方式，默认使用 FBT'),
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 10,
                  ),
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
    final selectedCategory = _findCategory(_category);
    final rateText = _categoryRateText(_categoryRate);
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
          FieldLabel(
            '选择分类',
            key: _RequiredProductField.category.marker(),
            required: true,
          ),
          _CategorySelectionField(
            category: selectedCategory,
            rateText: rateText,
            isLoadingRate: _isLoadingCategoryRate,
            rateFailed: _categoryRateFailed,
            onTap: _openCategoryPicker,
          ),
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
            key: _RequiredProductField.productName.marker(),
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
          FieldLabel(
            'Title(销售标题)',
            key: _RequiredProductField.title.marker(),
            required: true,
          ),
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
                  key: const Key('product-brand-select'),
                  value: _brand,
                  hint: '请选择品牌',
                  items: [
                    for (final brand in _availableBrandOptions)
                      DropdownMenuItem(
                        value: brand,
                        child: Text(context.localizeFallback(brand)),
                      ),
                  ],
                  onChanged: (value) => setState(() => _brand = value),
                ),
                requiredField: _RequiredProductField.brand,
              ),
              _labeledField(
                '原产地',
                AppSelect<String>(
                  value: _origin,
                  hint: '请选择',
                  items: [
                    DropdownMenuItem(
                      value: '中国',
                      child: Text(context.tr('ui.china', '中国')),
                    ),
                    DropdownMenuItem(
                      value: '美国',
                      child: Text(context.tr('ui.united_states', '美国')),
                    ),
                    DropdownMenuItem(
                      value: '日本',
                      child: Text(context.tr('ui.japan', '日本')),
                    ),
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
                requiredField: _RequiredProductField.price,
                requiredMarkerQualifier: 'summary',
              ),
              _labeledField(
                '销售单位',
                AppSelect<String>(
                  key: const Key('product-sales-unit-select'),
                  value: _salesUnit,
                  enabled: false,
                  items: const [
                    DropdownMenuItem(value: 'PCS', child: Text('PCS')),
                  ],
                  onChanged: null,
                ),
                requiredField: _RequiredProductField.salesUnit,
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
                Text(
                  context.tr('ui.optional_c539', '(可选)'),
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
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
                  Text(
                    context.tr('ui.variant_mode', '规格模式：'),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _SpecModeButton(
                    label: context.tr('ui.single_variant', '单规格'),
                    selected: _specMode == 1,
                    onTap: () => setState(() => _specMode = 1),
                  ),
                  const SizedBox(width: 8),
                  _SpecModeButton(
                    label: context.tr('ui.two_variants', '双规格'),
                    selected: _specMode == 2,
                    onTap: () => setState(() => _specMode = 2),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSpecCategoryRule(),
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
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      context.tr('ui.bulk_actions', '批量操作'),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    AppButton(
                      key: const Key('batch-sku-price'),
                      label: '批量价格',
                      icon: Icons.payments_outlined,
                      onPressed: _batchSetSkuPrice,
                      variant: AppButtonVariant.outline,
                      small: true,
                    ),
                    AppButton(
                      key: const Key('batch-sku-stock'),
                      label: '批量库存',
                      icon: Icons.inventory_2_outlined,
                      onPressed: _batchSetSkuStock,
                      variant: AppButtonVariant.outline,
                      small: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              _SkuTable(
                rows: _skuRows,
                specMode: _specMode,
                stockRequired: _deliveryType == 1,
                specImageRequired:
                    _categorySpecification?.imageRequired == true,
                generatingRows: _generatingSkuImages,
                onUploadImage: _pickSkuImage,
                onGenerateImage: _generateSkuImage,
                onClearImage: _clearSkuImage,
                onToggleDeleted: _toggleSkuDeleted,
                onCombinationChanged: (_) {
                  setState(() {});
                  _notifyRequiredFields();
                },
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
                      text: context.tr('ui.total', '共 '),
                      children: [
                        TextSpan(
                          text: '${_activeSkuRows.length}',
                          style: const TextStyle(
                            color: AppColors.gray700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_skuRows.length > _activeSkuRows.length)
                          TextSpan(
                            text: context.l10n.isEnglish
                                ? ' SKUs · Deleted '
                                      '${_skuRows.length - _activeSkuRows.length}'
                                : ' 个 SKU  ·  已删除 '
                                      '${_skuRows.length - _activeSkuRows.length} 个',
                            style: const TextStyle(
                              color: AppColors.red,
                              fontSize: 11,
                            ),
                          ),
                        if (_skuRows.length == _activeSkuRows.length)
                          TextSpan(text: context.tr('ui.skus', ' 个 SKU')),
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
            child: Text(
              context.tr('ui.core', '核心功能'),
              style: const TextStyle(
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

  Widget _buildSpecCategoryRule() {
    final specification = _categorySpecification;
    final required = specification?.imageRequired == true;
    final color = required ? AppColors.amber700 : AppColors.purple700;
    final background = required ? AppColors.amber50 : AppColors.purple50;
    final border = required ? AppColors.amber200 : const Color(0xFFE9D5FF);
    final text = _isLoadingCategorySpecification
        ? '正在读取当前分类的规格模板，确认规格图是否必填…'
        : _categorySpecificationFailed
        ? '规格图片规则读取失败；发布时会重新读取并由平台规则校验。'
        : specification == null
        ? '选择平台分类后，将自动检查该分类是否要求规格图片。'
        : required
        ? '当前分类的「${specification.name}」要求每个规格值上传图片。'
        : '当前分类不强制规格图片，仍可主动上传或使用 AI 生成。';
    return Container(
      key: const Key('category-spec-image-rule'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isLoadingCategorySpecification)
            SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(strokeWidth: 1.5, color: color),
            )
          else
            Icon(
              required
                  ? Icons.warning_amber_rounded
                  : Icons.rule_folder_outlined,
              size: 15,
              color: color,
            ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              context.localizeFallback(text),
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: required ? FontWeight.w600 : FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecField(int index) {
    final controller = index == 1 ? _spec1Controller : _spec2Controller;
    final bound = index == 1 ? _specName1Bound : _specName2Bound;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(
          '规格名称$index',
          key: _RequiredProductField.specName.marker(index),
          required: true,
          trailing: bound
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 12,
                      color: AppColors.purple600,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      context.tr('ui.category_mapping', '分类绑定'),
                      style: const TextStyle(
                        color: AppColors.purple600,
                        fontSize: 10,
                      ),
                    ),
                  ],
                )
              : null,
        ),
        AppTextField(
          key: Key('product-spec-name-$index'),
          controller: controller,
          hint: index == 1 ? '如：颜色' : '如：尺寸',
          readOnly: bound,
          onChanged: (_) {
            setState(() {});
            _notifyRequiredFields();
          },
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
                Text(
                  context.tr('ui.optional_c539', '(可选)'),
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: AppColors.purple600,
                ),
                const SizedBox(width: 4),
                Text(
                  context.tr('ui.add_attribute', '添加其他属性'),
                  style: const TextStyle(
                    color: AppColors.purple600,
                    fontSize: 13,
                  ),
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
    final videoTargetSelected = _isAiTarget(AiEditTarget.productVideo);
    final missingVideoFields = videoTargetSelected
        ? _videoGenerationMissingFields
        : const <String>[];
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
              selected: videoTargetSelected,
              onTap: () => _selectAiTarget(AiEditTarget.productVideo),
            ),
          ),
          if (!videoTargetSelected)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InlineHint(
                children: [
                  Text(
                    context.tr(
                      'ui.select_ai_edit_next',
                      '选择视频旁的“AI 编辑”后，才能生成新的商品视频。',
                    ),
                    style: _helpStyle,
                  ),
                ],
              ),
            ),
          if (missingVideoFields.isNotEmpty)
            Padding(
              key: const Key('product-video-required-fields'),
              padding: const EdgeInsets.only(bottom: 8),
              child: InlineHint(
                background: AppColors.amber50,
                border: AppColors.amber200,
                children: [
                  Text(
                    context.l10n.isEnglish
                        ? 'Complete required fields: '
                              '${missingVideoFields.map(context.localizeFallback).join(', ')}'
                        : '请先完善必填项：${missingVideoFields.join('、')}',
                    style: _helpStyle,
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (videoTargetSelected)
                AppButton(
                  key: const Key('product-video-generate'),
                  label: _isGeneratingVideo ? '正在生成视频...' : 'AI 生成视频',
                  icon: Icons.movie_creation_outlined,
                  onPressed: _isGeneratingVideo || missingVideoFields.isNotEmpty
                      ? null
                      : _generateVideo,
                  variant: AppButtonVariant.soft,
                  small: true,
                ),
              AppButton(
                key: const Key('product-video-analyze'),
                label: _isAnalyzingVideo ? '正在分析视频...' : 'AI 理解视频',
                icon: Icons.analytics_outlined,
                onPressed: _isAnalyzingVideo ? null : _analyzeVideo,
                variant: AppButtonVariant.soft,
                small: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _AiAssetSelectionFrame(
            key: const Key('ai-target-product-video'),
            selected: videoTargetSelected,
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
                        Text(
                          context.tr('ui.enter_video_url', '或输入视频链接'),
                          style: const TextStyle(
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
                    InlineHint(
                      children: [
                        Text(
                          context.tr(
                            'ui.1_dimensions_upload_1',
                            '1. 尺寸：可上传 1:1 或 16:9 比例视频',
                          ),
                          style: _helpStyle,
                        ),
                        Text(
                          context.tr(
                            'ui.2_duration_up_60',
                            '2. 时长：≤60s，建议30s以内',
                          ),
                          style: _helpStyle,
                        ),
                        Text(
                          context.tr('ui.3_size_10_mb', '3. 大小：建议10MB以内'),
                          style: _helpStyle,
                        ),
                        Text(
                          context.tr(
                            'ui.4_formats_rmvb_avi',
                            '4. 格式：RMVB、AVI、MP4',
                          ),
                          style: _helpStyle,
                        ),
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
            key: _RequiredProductField.productImage.marker(),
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
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton(
                    key: const Key('product-media-ai-generate'),
                    label: _isGeneratingCarouselImage ? '正在生成轮播图' : 'AI 生成轮播图',
                    icon: Icons.auto_awesome_rounded,
                    onPressed: _isGeneratingCarouselImage
                        ? null
                        : () => _generateProductMediaImage(
                            ProductMediaImageKind.carousel,
                          ),
                    variant: AppButtonVariant.outline,
                    trailing: _isGeneratingCarouselImage
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 1.5),
                          )
                        : null,
                  ),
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
                InlineHint(
                  children: [
                    Text(
                      context.tr(
                        'ui.1_max_10_mb',
                        '1. 单张大小不超过10MB，支持 jpg、png、gif、webp',
                      ),
                      style: _helpStyle,
                    ),
                    Text(
                      context.tr(
                        'product.image_size_20',
                        '2. 图片尺寸：最小800x800px，最大1300x1300px，分辨率最好达到720dpi，不超过20张',
                      ),
                      style: _helpStyle,
                    ),
                    Text(
                      context.tr(
                        'ui.3_requirements_no_border',
                        '3. 图片要求：无边框、无文字、无水印',
                      ),
                      style: _helpStyle,
                    ),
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
                Text(
                  context.tr('ui.drag_thumbnails_reorder', '(拖拽缩略图可排序)'),
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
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
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton(
                  label: '添加详情图',
                  icon: Icons.add_rounded,
                  onPressed: _pickDetailImages,
                  variant: AppButtonVariant.outline,
                ),
                AppButton(
                  key: const Key('product-detail-ai-generate'),
                  label: _isGeneratingDetailImage ? '正在生成详情图' : 'AI 生成详情图',
                  icon: Icons.auto_awesome_rounded,
                  onPressed: _isGeneratingDetailImage
                      ? null
                      : () => _generateProductMediaImage(
                          ProductMediaImageKind.detail,
                        ),
                  variant: AppButtonVariant.outline,
                  trailing: _isGeneratingDetailImage
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.5),
                        )
                      : null,
                ),
              ],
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
                  context.l10n.isEnglish
                      ? '— Image ${i + 1} —'
                      : '— 第 ${i + 1} 张 —',
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
          const SizedBox(height: 10),
          InlineHint(
            children: [
              Text(
                context.tr(
                  'ui.1_max_10_mb',
                  '1. 单张大小不超过10MB，支持 jpg、png、gif、webp',
                ),
                style: _helpStyle,
              ),
              Text(
                context.tr(
                  'product.image_size_50',
                  '2. 图片尺寸：最小800x800px，最大1300x1300px，分辨率最好达到720dpi，不超过50张',
                ),
                style: _helpStyle,
              ),
              Text(
                context.tr(
                  'ui.3_requirements_no_border',
                  '3. 图片要求：无边框、无文字、无水印',
                ),
                style: _helpStyle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _labeledField(
    String label,
    Widget child, {
    _RequiredProductField? requiredField,
    String? requiredMarkerQualifier,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(
          label,
          key: requiredField?.marker(requiredMarkerQualifier),
          required: requiredField != null,
        ),
        child,
      ],
    );
  }

  List<String> get _availableCategoryOptions =>
      widget.categories.map((category) => category.path).toSet().toList();

  MerchantCategory? _findCategory(String? path) {
    final normalized = _normalizeCategoryPath(path ?? '');
    if (normalized.isEmpty) return null;
    for (final category in widget.categories) {
      if (_normalizeCategoryPath(category.path) == normalized) return category;
    }
    return null;
  }

  Future<void> _openCategoryPicker() async {
    if (widget.categories.isEmpty) {
      widget.onMessage('平台分类尚未加载，请稍后重试');
      return;
    }
    final selection = await showDialog<CategoryPickerSelection>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.38),
      builder: (context) => CategoryPickerDialog(
        categories: widget.categories,
        selectedPath: _category ?? '',
        initialRate: _categoryRate,
        tradeForm: widget.tradeForm,
        loadRate: widget.categoryRateLoader,
      ),
    );
    if (selection == null || !mounted) return;
    setState(() {
      _category = selection.category.path;
      _categoryRate = selection.rate;
      _isLoadingCategoryRate = false;
      _categoryRateFailed = false;
      _categorySpecification = null;
      _categorySpecificationLoaded = false;
      _isLoadingCategorySpecification = false;
      _categorySpecificationFailed = false;
      _categorySpecificationRequest++;
      if (_specName1Bound) _spec1Controller.clear();
      if (_specName2Bound) _spec2Controller.clear();
      _specName1Bound = false;
      _specName2Bound = false;
    });
    _notifyRequiredFields();
    _scheduleCategorySpecificationLoad();
  }

  void _scheduleCategoryRateLoad() {
    if (_category == null ||
        _categoryRate != null ||
        _isLoadingCategoryRate ||
        _categoryRateFailed ||
        widget.categoryRateLoader == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _categoryRate != null ||
          _isLoadingCategoryRate ||
          _categoryRateFailed ||
          widget.categoryRateLoader == null) {
        return;
      }
      final category = _findCategory(_category);
      if (category != null) _loadCategoryRate(category);
    });
  }

  Future<void> _loadCategoryRate(MerchantCategory category) async {
    final loader = widget.categoryRateLoader;
    if (loader == null) return;
    final request = ++_categoryRateRequest;
    setState(() {
      _isLoadingCategoryRate = true;
      _categoryRateFailed = false;
    });
    try {
      final rate = await loader(category.id);
      if (!mounted ||
          request != _categoryRateRequest ||
          _findCategory(_category)?.id != category.id) {
        return;
      }
      setState(() {
        _categoryRate = rate;
        _isLoadingCategoryRate = false;
      });
    } on Object {
      if (!mounted ||
          request != _categoryRateRequest ||
          _findCategory(_category)?.id != category.id) {
        return;
      }
      setState(() {
        _isLoadingCategoryRate = false;
        _categoryRateFailed = true;
      });
    }
  }

  String _categoryRateText(MerchantCategoryRate? rate) {
    if (rate == null) return '';
    final vat = switch (widget.tradeForm) {
      1 => rate.localTradeVat,
      2 => rate.crossborderTradeVat,
      _ => rate.localTradeVat ?? rate.crossborderTradeVat,
    };
    final vatLabel = switch (widget.tradeForm) {
      1 => '本土增值税',
      2 => '跨境增值税',
      _ => '增值税',
    };
    return '$vatLabel ${_formatCategoryPercent(vat)}  ·  抽佣比例 '
        '${_formatCategoryPercent(rate.commissionPercentage)}';
  }

  void _scheduleCategorySpecificationLoad() {
    if (_category == null ||
        _categorySpecification != null ||
        _categorySpecificationLoaded ||
        _isLoadingCategorySpecification ||
        _categorySpecificationFailed ||
        widget.categorySpecificationLoader == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _categorySpecification != null ||
          _categorySpecificationLoaded ||
          _isLoadingCategorySpecification ||
          _categorySpecificationFailed ||
          widget.categorySpecificationLoader == null) {
        return;
      }
      final category = _findCategory(_category);
      if (category != null) _loadCategorySpecification(category);
    });
  }

  Future<void> _loadCategorySpecification(MerchantCategory category) async {
    final loader = widget.categorySpecificationLoader;
    if (loader == null) return;
    final request = ++_categorySpecificationRequest;
    setState(() {
      _isLoadingCategorySpecification = true;
      _categorySpecificationFailed = false;
    });
    try {
      final specification = await loader(category.id);
      if (!mounted ||
          request != _categorySpecificationRequest ||
          _findCategory(_category)?.id != category.id) {
        return;
      }
      setState(() {
        _categorySpecification = specification;
        _categorySpecificationLoaded = true;
        _isLoadingCategorySpecification = false;
        final names = specification?.boundNames ?? const <String>[];
        if (names.isNotEmpty &&
            (_specName1Bound || _spec1Controller.text.trim().isEmpty)) {
          _spec1Controller.text = names.first;
          _specName1Bound = true;
        }
        if (names.length > 1 &&
            (_specName2Bound || _spec2Controller.text.trim().isEmpty)) {
          _spec2Controller.text = names[1];
          _specName2Bound = true;
        }
      });
      _notifyRequiredFields();
    } on Object {
      if (!mounted ||
          request != _categorySpecificationRequest ||
          _findCategory(_category)?.id != category.id) {
        return;
      }
      setState(() {
        _isLoadingCategorySpecification = false;
        _categorySpecificationLoaded = true;
        _categorySpecificationFailed = true;
      });
      widget.onMessage('分类规格图片规则读取失败，发布时会再次校验');
    }
  }

  List<String> get _availableBrandOptions => [
    '无',
    ...widget.brands.map((brand) => brand.name).toSet(),
  ];
}

class _CategorySelectionField extends StatelessWidget {
  const _CategorySelectionField({
    required this.category,
    required this.rateText,
    required this.isLoadingRate,
    required this.rateFailed,
    required this.onTap,
  });

  final MerchantCategory? category;
  final String rateText;
  final bool isLoadingRate;
  final bool rateFailed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('product-category-picker'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.account_tree_outlined,
              size: 17,
              color: AppColors.textFaint,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category?.path ??
                        context.tr('ui.select_product_category', '请选择商品分类'),
                    style: TextStyle(
                      color: category == null
                          ? AppColors.textFaint
                          : AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  if (rateText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      rateText,
                      key: const Key('product-category-rate'),
                      style: const TextStyle(
                        color: Color(0xFF0F8F8F),
                        fontSize: 11,
                      ),
                    ),
                  ] else if (isLoadingRate || rateFailed) ...[
                    const SizedBox(height: 4),
                    Text(
                      isLoadingRate
                          ? context.tr(
                              'ui.loading_vat_b1dbff',
                              '正在获取增值税与抽佣比例...',
                            )
                          : context.tr(
                              'ui.failed_load_rates_select',
                              '费率获取失败，重新选择可重试',
                            ),
                      style: TextStyle(
                        color: isLoadingRate
                            ? AppColors.textFaint
                            : AppColors.red,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.textFaint,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

String _normalizeCategoryPath(String value) => value
    .split(RegExp(r'\s*>\s*'))
    .map((part) => part.trim())
    .where((part) => part.isNotEmpty)
    .join('>')
    .toLowerCase();

String _formatCategoryPercent(double? value) {
  if (value == null || !value.isFinite) return '0%';
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return '$text%';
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

class _BatchSkuValueDialog extends StatefulWidget {
  const _BatchSkuValueDialog({
    required this.title,
    required this.fieldLabel,
    required this.hint,
    required this.confirmKey,
  });

  final String title;
  final String fieldLabel;
  final String hint;
  final Key confirmKey;

  @override
  State<_BatchSkuValueDialog> createState() => _BatchSkuValueDialogState();
}

class _BatchSkuValueDialogState extends State<_BatchSkuValueDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.localizeFallback(widget.title)),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(widget.fieldLabel, required: true),
            AppTextField(
              controller: _controller,
              hint: widget.hint,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const HelpText('将覆盖当前所有 SKU 的对应字段'),
          ],
        ),
      ),
      actions: [
        AppButton(label: '取消', onPressed: () => Navigator.of(context).pop()),
        AppButton(
          key: widget.confirmKey,
          label: '应用到全部',
          onPressed: _submit,
          variant: AppButtonVariant.primary,
        ),
      ],
    );
  }
}

List<String> _combinationParts(String combination) {
  final parts = combination
      .split(RegExp(r'\s*/\s*'))
      .map((part) => part.trim())
      .toList();
  return [parts.isEmpty ? '' : parts.first, if (parts.length > 1) parts[1]];
}

class _SkuRow {
  _SkuRow(
    String combination,
    String price,
    String stock,
    String code, {
    this.picture,
  }) : primaryValueController = TextEditingController(
         text: _combinationParts(combination).first,
       ),
       secondaryValueController = TextEditingController(
         text: _combinationParts(combination).length > 1
             ? _combinationParts(combination)[1]
             : '',
       ),
       priceController = TextEditingController(text: price),
       stockController = TextEditingController(text: stock),
       codeController = TextEditingController(text: code);

  final TextEditingController primaryValueController;
  final TextEditingController secondaryValueController;
  final TextEditingController priceController;
  final TextEditingController stockController;
  final TextEditingController codeController;
  PickedUpload? picture;
  bool isDeleted = false;

  String get combination {
    final primary = primaryValueController.text.trim();
    final secondary = secondaryValueController.text.trim();
    return secondary.isEmpty ? primary : '$primary / $secondary';
  }

  void dispose() {
    primaryValueController.dispose();
    secondaryValueController.dispose();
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
    required this.specImageRequired,
    required this.generatingRows,
    required this.onUploadImage,
    required this.onGenerateImage,
    required this.onClearImage,
    required this.onToggleDeleted,
    required this.onCombinationChanged,
    required this.onChanged,
  });

  final List<_SkuRow> rows;
  final int specMode;
  final bool stockRequired;
  final bool specImageRequired;
  final Set<_SkuRow> generatingRows;
  final ValueChanged<_SkuRow> onUploadImage;
  final ValueChanged<_SkuRow> onGenerateImage;
  final ValueChanged<_SkuRow> onClearImage;
  final ValueChanged<_SkuRow> onToggleDeleted;
  final ValueChanged<_SkuRow> onCombinationChanged;
  final VoidCallback onChanged;

  _RequiredProductField? _requiredField(int column) {
    return switch (column) {
      0 => specImageRequired ? _RequiredProductField.specImage : null,
      1 => _RequiredProductField.skuCombination,
      2 => _RequiredProductField.price,
      3 => stockRequired ? _RequiredProductField.stock : null,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    const widths = [104.0, 222.0, 86.0, 76.0, 118.0, 44.0];
    const labels = ['规格图', '规格组合', '价格 (￥)', '库存', 'SKU编码', '操作'];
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
                            key: _requiredField(i)?.marker('sku-header'),
                            required: _requiredField(i) != null,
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
                      Expanded(
                        child: Center(
                          child: Text(
                            context.tr(
                              'ui.enter_variants_81bc91',
                              '输入规格后生成 SKU',
                            ),
                            style: const TextStyle(
                              color: AppColors.textFaint,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              for (var index = 0; index < rows.length; index++)
                Container(
                  decoration: BoxDecoration(
                    color: rows[index].isDeleted
                        ? const Color(0xFFFFFBFB)
                        : Colors.white,
                    border: const Border(
                      top: BorderSide(color: AppColors.softBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      _SkuImageCell(
                        width: widths[0],
                        rowIndex: index,
                        picture: rows[index].picture,
                        required: specImageRequired,
                        enabled: !rows[index].isDeleted,
                        generating: generatingRows.contains(rows[index]),
                        onUpload: () => onUploadImage(rows[index]),
                        onGenerate: () => onGenerateImage(rows[index]),
                        onClear: () => onClearImage(rows[index]),
                      ),
                      _SkuCombinationInputs(
                        width: widths[1],
                        rowIndex: index,
                        primaryController: rows[index].primaryValueController,
                        secondaryController:
                            rows[index].secondaryValueController,
                        dual: specMode == 2,
                        readOnly: rows[index].isDeleted,
                        onChanged: () => onCombinationChanged(rows[index]),
                      ),
                      _SkuCell(
                        width: widths[2],
                        controller: rows[index].priceController,
                        onChanged: onChanged,
                        readOnly: rows[index].isDeleted,
                      ),
                      _SkuCell(
                        width: widths[3],
                        controller: rows[index].stockController,
                        onChanged: onChanged,
                        readOnly: rows[index].isDeleted,
                      ),
                      _SkuCell(
                        width: widths[4],
                        controller: rows[index].codeController,
                        readOnly: rows[index].isDeleted,
                      ),
                      SizedBox(
                        width: widths[5],
                        child: IconButton(
                          key: Key('sku-toggle-delete-$index'),
                          onPressed: () => onToggleDeleted(rows[index]),
                          icon: Icon(
                            rows[index].isDeleted
                                ? Icons.restore_rounded
                                : Icons.delete_outline_rounded,
                            size: 17,
                          ),
                          color: rows[index].isDeleted
                              ? AppColors.green600
                              : AppColors.textFaint,
                          hoverColor: rows[index].isDeleted
                              ? AppColors.green50
                              : const Color(0xFFFEE2E2),
                          tooltip: rows[index].isDeleted
                              ? context.tr('ui.restore', '恢复')
                              : context.tr('ui.mark_deleted', '标记删除'),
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

class _SkuImageCell extends StatelessWidget {
  const _SkuImageCell({
    required this.width,
    required this.rowIndex,
    required this.picture,
    required this.required,
    required this.enabled,
    required this.generating,
    required this.onUpload,
    required this.onGenerate,
    required this.onClear,
  });

  final double width;
  final int rowIndex;
  final PickedUpload? picture;
  final bool required;
  final bool enabled;
  final bool generating;
  final VoidCallback onUpload;
  final VoidCallback onGenerate;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final image = picture;
    return Opacity(
      opacity: enabled ? 1 : 0.52,
      child: SizedBox(
        width: width,
        height: 48,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Row(
            children: [
              Expanded(
                child: _HoverImageEnlargement(
                  image: image,
                  child: InkWell(
                    key: Key('sku-image-upload-$rowIndex'),
                    onTap: enabled ? onUpload : null,
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      height: 38,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.gray50,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: image == null && required
                              ? AppColors.amber200
                              : AppColors.border,
                        ),
                      ),
                      child: image == null
                          ? Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 16,
                              color: required
                                  ? AppColors.amber700
                                  : AppColors.textFaint,
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                _ImageSurface(image: image, small: true),
                                Positioned(
                                  right: 0,
                                  top: 0,
                                  child: InkWell(
                                    onTap: enabled ? onClear : null,
                                    child: Container(
                                      padding: const EdgeInsets.all(1),
                                      color: Colors.black.withValues(
                                        alpha: 0.58,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 3),
              SizedBox(
                width: 24,
                height: 38,
                child: generating
                    ? const Padding(
                        padding: EdgeInsets.all(6),
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      )
                    : IconButton(
                        key: Key('sku-image-ai-$rowIndex'),
                        onPressed: enabled ? onGenerate : null,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: context.tr(
                          'ui.generate_variant_image_ai',
                          'AI 生成规格图',
                        ),
                        icon: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 15,
                          color: AppColors.purple600,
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

class _SkuCombinationInputs extends StatelessWidget {
  const _SkuCombinationInputs({
    required this.width,
    required this.rowIndex,
    required this.primaryController,
    required this.secondaryController,
    required this.dual,
    required this.readOnly,
    required this.onChanged,
  });

  final double width;
  final int rowIndex;
  final TextEditingController primaryController;
  final TextEditingController secondaryController;
  final bool dual;
  final bool readOnly;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 48,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Row(
          children: [
            Expanded(
              child: _SkuValueField(
                key: Key('sku-combination-primary-$rowIndex'),
                controller: primaryController,
                hint: dual ? '规格值1' : '如：黑色',
                readOnly: readOnly,
                invalid: !readOnly && primaryController.text.trim().isEmpty,
                onChanged: onChanged,
              ),
            ),
            if (dual) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '/',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: _SkuValueField(
                  key: Key('sku-combination-secondary-$rowIndex'),
                  controller: secondaryController,
                  hint: '规格值2',
                  readOnly: readOnly,
                  invalid: !readOnly && secondaryController.text.trim().isEmpty,
                  onChanged: onChanged,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SkuValueField extends StatelessWidget {
  const _SkuValueField({
    super.key,
    required this.controller,
    required this.hint,
    required this.readOnly,
    required this.invalid,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final bool readOnly;
  final bool invalid;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      onChanged: (_) => onChanged(),
      style: TextStyle(
        color: readOnly ? AppColors.textFaint : AppColors.gray700,
        fontSize: 11.5,
      ),
      decoration: InputDecoration(
        filled: readOnly,
        fillColor: readOnly ? AppColors.gray50 : null,
        hintText: context.localizeFallback(hint),
        hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 10.5),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(
            color: invalid ? AppColors.red : AppColors.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(
            color: invalid ? AppColors.red : AppColors.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: const BorderSide(color: AppColors.purple),
        ),
      ),
    );
  }
}

class _SkuCell extends StatelessWidget {
  const _SkuCell({
    required this.width,
    required this.controller,
    this.onChanged,
    this.readOnly = false,
  });

  final double width;
  final TextEditingController controller;
  final VoidCallback? onChanged;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: TextField(
          controller: controller,
          readOnly: readOnly,
          onChanged: (_) => onChanged?.call(),
          style: TextStyle(
            color: readOnly ? AppColors.textFaint : AppColors.gray700,
            fontSize: 11.5,
          ),
          decoration: InputDecoration(
            filled: readOnly,
            fillColor: readOnly ? AppColors.gray50 : null,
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

class _VideoGenerationDialog extends StatefulWidget {
  const _VideoGenerationDialog({required this.productName});

  final String productName;

  @override
  State<_VideoGenerationDialog> createState() => _VideoGenerationDialogState();
}

class _VideoGenerationDialogState extends State<_VideoGenerationDialog> {
  late final TextEditingController _promptController;

  @override
  void initState() {
    super.initState();
    _promptController = TextEditingController(
      text: widget.productName.isEmpty
          ? 'A slow cinematic camera orbit around the product, clean studio '
                'lighting, realistic materials, no text or watermark.'
          : 'A slow cinematic camera orbit around ${widget.productName}, '
                'clean studio lighting, realistic materials, no text or '
                'watermark.',
    );
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('ui.generate_product_video_ai', 'AI 生成商品视频'),
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'product.video_generation_notice',
                  '根据当前模型服务商使用 OpenAI Sora、千问万相、智谱 CogVideoX 或 Gemini Veo 异步生成。若已有商品图，会自动作为首帧参考。',
                ),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('product-video-prompt'),
                controller: _promptController,
                maxLength: 512,
                minLines: 4,
                maxLines: 7,
                decoration: InputDecoration(
                  labelText: context.tr('ui.video_prompt', '视频提示词'),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.tr('common.cancel', '取消')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const Key('product-video-prompt-confirm'),
                    onPressed: () {
                      final prompt = _promptController.text.trim();
                      if (prompt.isNotEmpty) Navigator.of(context).pop(prompt);
                    },
                    icon: const Icon(Icons.movie_creation_outlined, size: 16),
                    label: Text(context.tr('ui.start_generating', '开始生成')),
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
    return _HoverImageEnlargement(
      image: image,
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

class _HoverImageEnlargement extends StatefulWidget {
  const _HoverImageEnlargement({required this.image, required this.child});

  final PickedUpload? image;
  final Widget child;

  @override
  State<_HoverImageEnlargement> createState() => _HoverImageEnlargementState();
}

class _HoverImageEnlargementState extends State<_HoverImageEnlargement> {
  OverlayEntry? _entry;
  bool _hovering = false;

  @override
  void dispose() {
    _removePreview();
    super.dispose();
  }

  void _showPreview() {
    final image = widget.image;
    if (image == null || _hovering) return;
    _hovering = true;
    final overlay = Overlay.of(context, rootOverlay: true);
    final target = context.findRenderObject() as RenderBox?;
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    if (target == null || !target.hasSize || overlayBox == null) {
      _hovering = false;
      return;
    }
    final previewSize = math
        .min(
          360.0,
          math.min(overlayBox.size.width, overlayBox.size.height) - 24,
        )
        .clamp(120.0, 360.0)
        .toDouble();
    final origin = target.localToGlobal(Offset.zero, ancestor: overlayBox);
    var left = origin.dx + target.size.width + 12;
    if (left + previewSize > overlayBox.size.width - 12) {
      left = origin.dx - previewSize - 12;
    }
    left = left.clamp(12.0, overlayBox.size.width - previewSize - 12);
    final top = (origin.dy + target.size.height / 2 - previewSize / 2).clamp(
      12.0,
      overlayBox.size.height - previewSize - 12,
    );
    _entry = OverlayEntry(
      builder: (context) => Positioned(
        key: const Key('image-hover-preview'),
        left: left,
        top: top,
        width: previewSize,
        height: previewSize,
        child: IgnorePointer(
          child: Material(
            color: Colors.white,
            elevation: 12,
            shadowColor: Colors.black.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: _ImageSurface(image: image, small: false),
          ),
        ),
      ),
    );
    overlay.insert(_entry!);
  }

  void _removePreview() {
    _hovering = false;
    _entry?.remove();
    _entry = null;
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _showPreview(),
      onExit: (_) => _removePreview(),
      child: widget.child,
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
                    context.l10n.isEnglish ? 'Image $index' : '第$index张',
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
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          context.tr('ui.selected_by_ai', 'AI 已选中'),
                          style: const TextStyle(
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
