import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../services/file_upload.dart';
import '../services/material_ingest.dart';
import '../services/product_material_validation.dart';
import '../services/upload_types.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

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
    required this.inputCharacterLimit,
  });

  final bool desktop;
  final ValueChanged<String> onMessage;
  final bool isAnalyzing;
  final bool isAnalysisComplete;
  final VoidCallback onAnalyze;
  final VoidCallback onOpenPrompt;
  final ValueChanged<bool> onMaterialAvailabilityChanged;
  final int inputCharacterLimit;

  @override
  State<MaterialPanel> createState() => MaterialPanelState();
}

class MaterialPanelState extends State<MaterialPanel> {
  final List<PickedUpload> _uploads = [];
  final TextEditingController _productInfoController = TextEditingController();
  bool _isPicking = false;
  bool _lastMaterialAvailability = false;
  StreamSubscription<List<PickedUpload>>? _dropSubscription;

  @override
  void initState() {
    super.initState();
    _dropSubscription = watchMaterialDropOrPaste().listen((files) {
      if (!mounted || files.isEmpty) return;
      _addUploads(files);
    });
  }

  @override
  void dispose() {
    _dropSubscription?.cancel();
    _productInfoController.dispose();
    super.dispose();
  }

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
      setState(() => _uploads.addAll(sanitized.uploads));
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
    setState(() => _uploads.remove(upload));
    _syncMaterialAvailability();
  }

  void _resetMaterials() {
    setState(() {
      _uploads.clear();
      _productInfoController.clear();
    });
    _syncMaterialAvailability();
    widget.onMessage('产品素材已重置');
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionTitle(
                      '产品素材',
                      icon: Icons.description_outlined,
                      margin: EdgeInsets.zero,
                    ),
                    SizedBox(height: 2),
                    Text(
                      '支持图片、视频、CSV 和文字素材',
                      style: TextStyle(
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
                  '${_uploads.length} 个素材',
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.drive_folder_upload_outlined,
                      size: 13,
                      color: AppColors.purple,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      '上传文件',
                      style: TextStyle(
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
                      const Text(
                        '拖拽上传或点击选择',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        '支持图片、视频和表格素材，AI 自动识别处理',
                        textAlign: TextAlign.center,
                        style: TextStyle(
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.edit_outlined,
                      size: 13,
                      color: AppColors.purple,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '商品信息',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Expanded(
                  child: TextField(
                    key: const Key('material-product-info-input'),
                    controller: _productInfoController,
                    expands: true,
                    minLines: null,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    cursorColor: AppColors.purple,
                    onChanged: (_) {
                      setState(() {});
                      _syncMaterialAvailability();
                    },
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 14,
                      height: 1.5,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          '请输入商品信息，建议包含以下内容：\n'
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
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.purple),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.content_paste_outlined,
                      size: 11,
                      color: Color(0xFFA78BFA),
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        '支持 Ctrl+V 直接粘贴图片作为产品素材',
                        style: TextStyle(
                          color: Color(0xFFA78BFA),
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${_formatCharacterCount(sourceMaterialCharacters)}'
                      ' / ${_formatCharacterCount(widget.inputCharacterLimit)} 字符',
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
              ? '分析中...'
              : isAnalysisComplete
              ? '重新分析'
              : '开始生成',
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
          label: '重置',
          icon: Icons.undo_rounded,
          onPressed: onReset,
        ),
      ],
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
