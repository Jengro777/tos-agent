import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/media/file_upload.dart';
import '../services/media/material_ingest.dart';
import '../services/media/product_material_validation.dart';
import '../services/media/upload_types.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

enum MaterialProductGenerationStatus { idle, generating, generated, failed }

class MaterialProductSummary {
  const MaterialProductSummary({
    required this.label,
    required this.materialCount,
    required this.active,
    this.generationStatus = MaterialProductGenerationStatus.idle,
  });

  final String label;
  final int materialCount;
  final bool active;
  final MaterialProductGenerationStatus generationStatus;
}

class MaterialPanel extends StatefulWidget {
  const MaterialPanel({
    super.key,
    required this.desktop,
    required this.onMessage,
    required this.isAnalyzing,
    required this.isAnalysisComplete,
    required this.onAnalyze,
    required this.onOpenPrompt,
    required this.onMaterialAvailabilityChanged,
    this.onProductChanged,
    this.onProductsChanged,
    this.showProductSelector = true,
    required this.inputCharacterLimit,
  });

  final bool desktop;
  final ValueChanged<String> onMessage;
  final bool isAnalyzing;
  final bool isAnalysisComplete;
  final VoidCallback onAnalyze;
  final VoidCallback onOpenPrompt;
  final ValueChanged<bool> onMaterialAvailabilityChanged;
  final ValueChanged<String>? onProductChanged;
  final ValueChanged<List<MaterialProductSummary>>? onProductsChanged;
  final bool showProductSelector;
  final int inputCharacterLimit;

  @override
  State<MaterialPanel> createState() => MaterialPanelState();
}

class MaterialPanelState extends State<MaterialPanel> {
  late final List<_ProductMaterials> _products;
  int _activeProductIndex = 0;
  int _nextProductOrdinal = 1;
  bool _isPicking = false;
  bool _lastMaterialAvailability = false;
  StreamSubscription<List<PickedUpload>>? _dropSubscription;

  @override
  void initState() {
    super.initState();
    _products = [_ProductMaterials(id: 0, label: '商品 A')];
    _dropSubscription = watchMaterialDropOrPaste().listen((files) {
      if (!mounted || files.isEmpty) return;
      _addUploads(files);
    });
  }

  @override
  void dispose() {
    _dropSubscription?.cancel();
    for (final product in _products) {
      product.dispose();
    }
    super.dispose();
  }

  _ProductMaterials get _activeProduct => _products[_activeProductIndex];

  List<PickedUpload> get _uploads => _activeProduct.uploads;

  TextEditingController get _productInfoController => _activeProduct.controller;

  Future<void> _pickFiles() async {
    if (_isPicking) return;
    setState(() => _isPicking = true);
    final files = await pickUploadFiles(allowTables: true);
    if (!mounted) return;
    setState(() => _isPicking = false);
    _addUploads(files);
  }

  void _addUploads(List<PickedUpload> files) {
    if (files.isEmpty) return;
    final sanitized = sanitizeProductMaterialUploads(files);
    if (sanitized.uploads.isNotEmpty) {
      setState(() {
        _uploads.addAll(sanitized.uploads);
        _markActiveProductDirty();
      });
      _notifyProducts();
    }
    _syncMaterialAvailability();
    final messages = <String>[
      if (sanitized.uploads.isNotEmpty) '已添加 ${sanitized.uploads.length} 个素材',
      if (sanitized.removedImages.isNotEmpty)
        '已自动移除 ${sanitized.removedImages.length} 个不支持的图片'
            '（${sanitized.removedImages.map((item) => item.name).take(3).join('、')}）',
    ];
    if (messages.isNotEmpty) widget.onMessage(messages.join('；'));
  }

  void _removeUpload(PickedUpload upload) {
    setState(() {
      _activeProduct.uploads.remove(upload);
      _markActiveProductDirty();
    });
    _syncMaterialAvailability();
    _notifyProducts();
  }

  void _resetMaterials() {
    setState(() {
      _activeProduct.uploads.clear();
      _activeProduct.controller.clear();
      _activeProduct.generationStatus = MaterialProductGenerationStatus.idle;
    });
    _syncMaterialAvailability();
    _notifyProducts();
    widget.onMessage('${_activeProduct.label} 的产品素材已重置');
  }

  void _addProduct() {
    if (widget.isAnalyzing) {
      widget.onMessage('AI 正在分析当前商品，请完成后再新增商品');
      return;
    }
    final ordinal = _nextProductOrdinal++;
    final product = _ProductMaterials(
      id: ordinal,
      label: _productLabel(ordinal),
    );
    setState(() {
      _products.add(product);
      _activeProductIndex = _products.length - 1;
    });
    _syncMaterialAvailability();
    _notifyProducts();
    widget.onProductChanged?.call(product.label);
    widget.onMessage('已新增 ${product.label}');
  }

  void _selectProduct(int index) {
    if (index == _activeProductIndex) return;
    if (widget.isAnalyzing) {
      widget.onMessage('AI 正在分析当前商品，请完成后再切换商品');
      return;
    }
    setState(() => _activeProductIndex = index);
    _syncMaterialAvailability();
    _notifyProducts();
    widget.onProductChanged?.call(_activeProduct.label);
  }

  void _removeProduct(int index) {
    if (_products.length <= 1) {
      widget.onMessage('至少保留一个商品');
      return;
    }
    final removed = _products[index];
    final removingActive = index == _activeProductIndex;
    setState(() {
      _products.removeAt(index);
      if (removingActive) {
        _activeProductIndex = index < _products.length
            ? index
            : _products.length - 1;
      } else if (index < _activeProductIndex) {
        _activeProductIndex--;
      }
    });
    _syncMaterialAvailability();
    _notifyProducts();
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
    if (removingActive) {
      widget.onProductChanged?.call(_activeProduct.label);
    }
    widget.onMessage('已移除 ${removed.label}');
  }

  void addProduct() => _addProduct();

  void selectProduct(int index) {
    if (index < 0 || index >= _products.length) return;
    _selectProduct(index);
  }

  void removeProduct(int index) {
    if (index < 0 || index >= _products.length) return;
    _removeProduct(index);
  }

  void updateProductGenerationStatus(
    String label,
    MaterialProductGenerationStatus status,
  ) {
    final product = _products.where((item) => item.label == label).firstOrNull;
    if (product == null || product.generationStatus == status) return;
    setState(() => product.generationStatus = status);
    _notifyProducts();
  }

  void cancelPendingGeneration() {
    final pending = [
      for (final product in _products)
        if (product.generationStatus ==
            MaterialProductGenerationStatus.generating)
          product,
    ];
    if (pending.isEmpty) return;
    setState(() {
      for (final product in pending) {
        product.generationStatus = MaterialProductGenerationStatus.idle;
      }
    });
    _notifyProducts();
  }

  void _markActiveProductDirty() {
    if (_activeProduct.generationStatus ==
            MaterialProductGenerationStatus.generating ||
        _activeProduct.generationStatus ==
            MaterialProductGenerationStatus.idle) {
      return;
    }
    _activeProduct.generationStatus = MaterialProductGenerationStatus.idle;
  }

  void _notifyProducts() {
    widget.onProductsChanged?.call([
      for (var index = 0; index < _products.length; index++)
        MaterialProductSummary(
          label: _products[index].label,
          materialCount: _products[index].materialCount,
          active: index == _activeProductIndex,
          generationStatus: _products[index].generationStatus,
        ),
    ]);
  }

  void _syncMaterialAvailability() {
    final available =
        _uploads.isNotEmpty || _productInfoController.text.trim().isNotEmpty;
    if (available == _lastMaterialAvailability) return;
    _lastMaterialAvailability = available;
    widget.onMaterialAvailabilityChanged(available);
  }

  List<PickedUpload> get sourceUploads => List.unmodifiable(_uploads);

  String get sourceDescription => _productInfoController.text.trim();

  String get activeProductLabel => _activeProduct.label;

  int get sourceMaterialCharacters {
    var characters = _productInfoController.text.length;
    for (final upload in _uploads) {
      final bytes = upload.bytes;
      if (bytes == null || !_isTextUpload(upload)) continue;
      characters +=
          '文件：${upload.name}\n'.length +
          utf8.decode(bytes, allowMalformed: true).length;
    }
    return characters;
  }

  String _productLabel(int ordinal) {
    if (ordinal >= 0 && ordinal < 26) {
      return '商品 ${String.fromCharCode(65 + ordinal)}';
    }
    return '商品 ${ordinal + 1}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: cardDecoration(radius: 12),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(
                      context.tr('ui.product_materials', '产品素材'),
                      icon: Icons.description_outlined,
                      margin: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr(
                        'ui.supports_images_video_csv',
                        '支持图片、视频、CSV 和文字素材',
                      ),
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 10,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  context.l10n.isEnglish
                      ? '${_uploads.length} materials'
                      : '${_uploads.length} 个素材',
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (widget.showProductSelector) ...[
            Row(
              children: [
                const Icon(
                  Icons.view_list_rounded,
                  size: 13,
                  color: AppColors.purple,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    context.tr('ui.product_list', '商品列表'),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  context.l10n.isEnglish
                      ? '${_products.length} products'
                      : '${_products.length} 个商品',
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var index = 0; index < _products.length; index++)
                  _ProductMaterialTab(
                    key: Key('material-product-tab-${_products[index].id}'),
                    label: context.localizeFallback(_products[index].label),
                    materialCount: _products[index].materialCount,
                    selected: index == _activeProductIndex,
                    enabled: !widget.isAnalyzing,
                    onTap: () => _selectProduct(index),
                  ),
                _AddProductTab(
                  enabled: !widget.isAnalyzing,
                  onTap: _addProduct,
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: _MaterialActions(
              isAnalyzing: widget.isAnalyzing,
              isAnalysisComplete: widget.isAnalysisComplete,
              onAnalyze: widget.onAnalyze,
              onOpenPrompt: widget.onOpenPrompt,
              onReset: _resetMaterials,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.only(bottom: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.softBorder)),
            ),
            child: Column(
              key: const Key('material-product-info-section'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  key: const Key('material-product-info-header'),
                  children: [
                    const Icon(
                      Icons.drive_folder_upload_outlined,
                      size: 13,
                      color: AppColors.purple,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      context.tr('ui.upload_files', '上传文件'),
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'JPG, PNG, WebP, CSV, TXT',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                DashedBorderBox(
                  onTap: _pickFiles,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      if (_isPicking)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 5),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.purple,
                            ),
                          ),
                        )
                      else
                        const Icon(
                          Icons.cloud_upload_outlined,
                          size: 21,
                          color: AppColors.purple,
                        ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('ui.drag_files_here_click', '拖拽上传或点击选择'),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr(
                          'ui.supports_images_f1f8ed',
                          '支持图片、视频和表格素材，AI 自动识别处理',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_uploads.isEmpty) ...[
                      const _EmptyMaterialTile(),
                      const _EmptyMaterialTile(),
                    ],
                    for (final upload in _uploads)
                      _UploadedMaterialTile(
                        upload: upload,
                        onRemove: () => _removeUpload(upload),
                      ),
                    _AddMaterialTile(onTap: _pickFiles),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final editorHeight = (constraints.maxHeight - 82).clamp(
                  100.0,
                  420.0,
                );
                return SingleChildScrollView(
                  child: Column(
                    key: const Key('material-product-info-section'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        key: const Key('material-product-info-header'),
                        children: [
                          const Icon(
                            Icons.edit_outlined,
                            size: 13,
                            color: AppColors.purple,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.tr('ui.product_information', '商品信息'),
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      SizedBox(
                        height: editorHeight,
                        child: TextField(
                          key: const Key('material-product-info-input'),
                          controller: _productInfoController,
                          expands: true,
                          minLines: null,
                          maxLines: null,
                          textAlignVertical: TextAlignVertical.top,
                          cursorColor: AppColors.purple,
                          onChanged: (_) {
                            setState(_markActiveProductDirty);
                            _syncMaterialAvailability();
                            _notifyProducts();
                          },
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 14,
                            height: 1.5,
                          ),
                          decoration: InputDecoration(
                            hintText: context.l10n.isEnglish
                                ? 'Enter product name, selling points, material, '
                                      'variants, dimensions, color/style, use cases '
                                      'and brand.'
                                : '请输入商品信息，建议包含以下内容：\n'
                                      '1. 商品名称/标题\n'
                                      '2. 核心卖点（3-5个）\n'
                                      '3. 材质/规格/尺寸\n'
                                      '4. 颜色/款式\n'
                                      '5. 使用场景/适用人群\n'
                                      '6. 价格区间\n'
                                      '7. 品牌（如有）\n'
                                      '——信息越详细，生成结果越精准——',
                            hintStyle: const TextStyle(
                              color: AppColors.textFaint,
                              fontSize: 13.5,
                              height: 1.55,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppColors.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppColors.purple,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        key: const Key('material-product-info-helper'),
                        children: [
                          const Icon(
                            Icons.content_paste_outlined,
                            size: 11,
                            color: Color(0xFFA78BFA),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              context.tr(
                                'ui.press_ctrl_v_paste',
                                '支持 Ctrl+V 直接粘贴图片作为产品素材',
                              ),
                              style: const TextStyle(
                                color: Color(0xFFA78BFA),
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_formatCharacterCount(sourceMaterialCharacters)}'
                            ' / ${_formatCharacterCount(widget.inputCharacterLimit)} '
                            '${context.tr('ui.characters', '字符')}',
                            key: const Key('material-character-count'),
                            style: TextStyle(
                              color:
                                  sourceMaterialCharacters >
                                      widget.inputCharacterLimit
                                  ? AppColors.red
                                  : AppColors.textFaint,
                              fontSize: 10,
                              fontWeight:
                                  sourceMaterialCharacters >
                                      widget.inputCharacterLimit
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ],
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

bool _isTextUpload(PickedUpload upload) {
  final extension = upload.name.split('.').last.toLowerCase();
  return const {
    'txt',
    'csv',
    'json',
    'html',
    'htm',
    'md',
    'tsv',
  }.contains(extension);
}

String _formatCharacterCount(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

class _MaterialActions extends StatelessWidget {
  const _MaterialActions({
    required this.isAnalyzing,
    required this.isAnalysisComplete,
    required this.onAnalyze,
    required this.onOpenPrompt,
    required this.onReset,
  });

  final bool isAnalyzing;
  final bool isAnalysisComplete;
  final VoidCallback onAnalyze;
  final VoidCallback onOpenPrompt;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppButton(
          label: isAnalyzing
              ? context.tr('ui.analyzing', '分析中...')
              : isAnalysisComplete
              ? context.tr('ui.analyze_again', '重新分析')
              : context.tr('ui.start_generating', '开始生成'),
          icon: isAnalyzing
              ? null
              : isAnalysisComplete
              ? Icons.refresh_rounded
              : Icons.play_arrow_rounded,
          onPressed: isAnalyzing ? null : onAnalyze,
          variant: isAnalysisComplete
              ? AppButtonVariant.soft
              : AppButtonVariant.primary,
          trailing: isAnalyzing
              ? const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: Colors.white,
                  ),
                )
              : null,
        ),
        AppButton(
          key: const Key('material-prompt-button'),
          label: 'Prompt',
          icon: Icons.terminal_rounded,
          onPressed: onOpenPrompt,
          variant: AppButtonVariant.outline,
        ),
        AppButton(
          key: const Key('material-reset'),
          label: context.tr('ui.reset', '重置'),
          icon: Icons.undo_rounded,
          onPressed: onReset,
        ),
      ],
    );
  }
}

class _ProductMaterials {
  _ProductMaterials({required this.id, required this.label});

  final int id;
  final String label;
  final List<PickedUpload> uploads = [];
  final TextEditingController controller = TextEditingController();
  MaterialProductGenerationStatus generationStatus =
      MaterialProductGenerationStatus.idle;

  int get materialCount =>
      uploads.length + (controller.text.trim().isEmpty ? 0 : 1);

  void dispose() {
    controller.dispose();
  }
}

class _ProductMaterialTab extends StatelessWidget {
  const _ProductMaterialTab({
    super.key,
    required this.label,
    required this.materialCount,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final int materialCount;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.purple50 : AppColors.gray50,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          constraints: const BoxConstraints(minHeight: 30),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: selected ? const Color(0xFFC4B5FD) : AppColors.gray200,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected
                    ? Icons.inventory_2_rounded
                    : Icons.inventory_2_outlined,
                size: 13,
                color: selected ? AppColors.purple600 : AppColors.textFaint,
              ),
              const SizedBox(width: 4),
              Text(
                context.localizeFallback(label),
                style: TextStyle(
                  color: selected
                      ? AppColors.purple700
                      : AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              if (materialCount > 0) ...[
                const SizedBox(width: 5),
                Container(
                  constraints: const BoxConstraints(minWidth: 15),
                  height: 15,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFFDDD6FE)
                        : AppColors.gray200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$materialCount',
                    style: TextStyle(
                      color: selected
                          ? AppColors.purple700
                          : AppColors.textMuted,
                      fontSize: 9,
                      height: 1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AddProductTab extends StatelessWidget {
  const _AddProductTab({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('material-product-add'),
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          constraints: const BoxConstraints(minHeight: 30),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppColors.gray300),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                size: 13,
                color: enabled ? AppColors.purple600 : AppColors.textFaint,
              ),
              const SizedBox(width: 3),
              Text(
                context.tr('ui.add_product', '新增商品'),
                style: TextStyle(
                  color: enabled ? AppColors.purple600 : AppColors.textFaint,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyMaterialTile extends StatelessWidget {
  const _EmptyMaterialTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.gray100,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: AppColors.gray200),
      ),
      child: const Icon(
        Icons.image_outlined,
        size: 18,
        color: AppColors.textFaint,
      ),
    );
  }
}

class _AddMaterialTile extends StatelessWidget {
  const _AddMaterialTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.gray50,
      borderRadius: BorderRadius.circular(5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: AppColors.gray300),
          ),
          child: const Icon(
            Icons.add_rounded,
            size: 15,
            color: AppColors.textFaint,
          ),
        ),
      ),
    );
  }
}

class _UploadedMaterialTile extends StatelessWidget {
  const _UploadedMaterialTile({required this.upload, required this.onRemove});

  final PickedUpload upload;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final extension = upload.name.split('.').last.toUpperCase();
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 48,
            height: 48,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.gray100,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: AppColors.gray200),
            ),
            child: upload.isImage && upload.bytes != null
                ? Image.memory(
                    upload.bytes!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.textFaint,
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        upload.isTable
                            ? Icons.table_chart_outlined
                            : upload.isVideo
                            ? Icons.movie_outlined
                            : Icons.insert_drive_file_outlined,
                        size: 18,
                        color: AppColors.purple,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        extension.length > 4
                            ? extension.substring(0, 4)
                            : extension,
                        style: const TextStyle(
                          color: AppColors.purple,
                          fontSize: 8,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
          ),
          Positioned(
            top: -5,
            right: -5,
            child: InkWell(
              onTap: onRemove,
              customBorder: const CircleBorder(),
              child: Container(
                width: 17,
                height: 17,
                decoration: const BoxDecoration(
                  color: AppColors.red,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.close_rounded,
                  size: 12,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
