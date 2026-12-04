import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../controllers/ai_chat_controller.dart';
import '../l10n/app_localizations.dart';
import '../models/ai_optimization.dart';
import '../services/media/file_upload.dart';
import '../services/media/folder_upload.dart';
import '../services/media/upload_types.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class AiChatPanel extends StatefulWidget {
  const AiChatPanel({
    super.key,
    required this.controller,
    required this.onOptimize,
    this.onRequest,
    this.selectedTarget = AiEditTarget.productCategory,
    this.selectedAssetLabels = const {},
    this.selectedOtherTarget = AiEditTarget.services,
    this.selectedOtherAssetLabels = const {},
    this.hasProductMaterials = false,
    this.hasSelectedProductTarget = false,
    this.hasSelectedOtherTarget = false,
    this.onClose,
    this.drawer = false,
    this.pickFiles,
    this.pickFolder,
  });

  final AiChatController controller;
  final AiOptimizeCallback onOptimize;
  final AiChatRequestHandler? onRequest;
  final AiEditTarget selectedTarget;
  final Set<String> selectedAssetLabels;
  final AiEditTarget selectedOtherTarget;
  final Set<String> selectedOtherAssetLabels;
  final bool hasProductMaterials;
  final bool hasSelectedProductTarget;
  final bool hasSelectedOtherTarget;
  final VoidCallback? onClose;
  final bool drawer;
  final Future<List<PickedUpload>> Function()? pickFiles;
  final Future<List<PickedUpload>> Function()? pickFolder;

  @override
  State<AiChatPanel> createState() => _AiChatPanelState();
}

class _AiChatPanelState extends State<AiChatPanel> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<PickedUpload> _attachments = [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_scrollToEnd);
  }

  @override
  void didUpdateWidget(covariant AiChatPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_scrollToEnd);
      widget.controller.addListener(_scrollToEnd);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scrollToEnd);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send([String? preset]) async {
    final text = preset ?? _inputController.text;
    if ((text.trim().isEmpty && _attachments.isEmpty) ||
        widget.controller.isSending) {
      return;
    }
    final hasSelectedTarget = widget.controller.context == AiChatContext.product
        ? widget.hasSelectedProductTarget
        : widget.hasSelectedOtherTarget;
    final hasMaterial = widget.hasProductMaterials || _attachments.isNotEmpty;
    if (!hasMaterial || !hasSelectedTarget) {
      _showContextWarning(
        hasMaterial: hasMaterial,
        hasSelectedTarget: hasSelectedTarget,
      );
      return;
    }
    final attachments = [
      for (final attachment in _attachments)
        AiChatAttachment(
          name: attachment.name,
          size: attachment.size,
          kind: attachment.isImage
              ? AiChatAttachmentKind.image
              : AiChatAttachmentKind.file,
          previewUrl: attachment.previewUrl,
          bytes: attachment.bytes,
        ),
    ];
    if (preset == null) _inputController.clear();
    setState(() => _attachments.clear());
    await widget.controller.send(
      text,
      widget.onOptimize,
      target: _activeTarget,
      targetLabel: _activeTargetLabel,
      attachments: attachments,
      requestHandler: widget.onRequest,
    );
  }

  void _showContextWarning({
    required bool hasMaterial,
    required bool hasSelectedTarget,
  }) {
    final message = !hasMaterial && !hasSelectedTarget
        ? '请先添加产品素材，并选择一个具体的 AI 编辑范围'
        : !hasMaterial
        ? '请先添加产品素材、文件或说明文字'
        : '请先选择一个具体的 AI 编辑范围';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('ai-chat-context-warning'),
          content: Text(context.localizeFallback(message)),
          behavior: SnackBarBehavior.floating,
          width: 340,
          duration: const Duration(seconds: 3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
  }

  Future<void> _pickAttachments({bool folder = false}) async {
    if (widget.controller.isSending) return;
    final files = folder
        ? await (widget.pickFolder?.call() ?? pickUploadFolder())
        : await (widget.pickFiles?.call() ?? pickUploadFiles());
    if (!mounted || files.isEmpty) return;
    setState(() => _attachments.addAll(files));
  }

  void _removeAttachment(PickedUpload attachment) {
    setState(() => _attachments.remove(attachment));
  }

  void _clearConversation() {
    setState(_attachments.clear);
    widget.controller.clear();
  }

  AiEditTarget get _activeTarget {
    return widget.controller.context == AiChatContext.product
        ? widget.selectedTarget
        : widget.selectedOtherTarget;
  }

  String get _activeTargetLabel {
    final target = _activeTarget;
    final assetLabels = widget.controller.context == AiChatContext.product
        ? widget.selectedAssetLabels
        : widget.selectedOtherAssetLabels;
    final targetLabel = context.localizeFallback(target.label);
    if (assetLabels.isEmpty) return targetLabel;
    if (assetLabels.length == 1) {
      return '$targetLabel · ${assetLabels.first}';
    }
    final orderedLabels = assetLabels.toList()..sort();
    return context.l10n.isEnglish
        ? '$targetLabel · ${assetLabels.length} selected: '
              '${orderedLabels.join(', ')}'
        : '$targetLabel · 已选择 ${assetLabels.length} 张：'
              '${orderedLabels.join('、')}';
  }

  void _selectContext(AiChatContext context) {
    widget.controller.setContext(context);
  }

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: widget.drawer ? null : cardDecoration(radius: 12),
      clipBehavior: widget.drawer ? Clip.none : Clip.antiAlias,
      child: Column(
        children: [
          _buildHeader(),
          const AppDivider(color: AppColors.gray100),
          _buildContextSelector(),
          _buildTargetBanner(),
          const AppDivider(color: AppColors.gray100),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.controller,
              builder: (context, _) {
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  itemCount:
                      widget.controller.messages.length +
                      (widget.controller.isSending ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= widget.controller.messages.length) {
                      return const _TypingBubble();
                    }
                    return _ChatBubble(
                      message: widget.controller.messages[index],
                    );
                  },
                );
              },
            ),
          ),
          AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) {
              if (widget.controller.messages.length > 2) {
                return const SizedBox.shrink();
              }
              return _buildSuggestions();
            },
          ),
          _buildComposer(),
        ],
      ),
    );

    if (widget.drawer) return SafeArea(child: content);
    return content;
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppColors.purple100,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: AppColors.purple600,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('ui.ai_optimization_assistant', 'AI 优化助手'),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const _OnlineDot(),
                    const SizedBox(width: 5),
                    Text(
                      context.tr(
                        'ui.you_can_continue_optimizing',
                        '可继续优化当前商品信息',
                      ),
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _clearConversation,
            icon: const Icon(Icons.refresh_rounded, size: 17),
            color: AppColors.textFaint,
            tooltip: context.tr('ui.clear_conversation', '清空对话'),
            visualDensity: VisualDensity.compact,
          ),
          if (widget.onClose != null)
            IconButton(
              key: const Key('ai-chat-close'),
              onPressed: widget.onClose,
              icon: const Icon(Icons.close_rounded, size: 18),
              color: AppColors.textFaint,
              tooltip: context.tr('common.close', '关闭'),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  Widget _buildContextSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: _ContextButton(
              key: const Key('ai-chat-context-product'),
              label: context.tr('product.details', '产品信息'),
              icon: Icons.inventory_2_outlined,
              selected: widget.controller.context == AiChatContext.product,
              onTap: () => _selectContext(AiChatContext.product),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ContextButton(
              key: const Key('ai-chat-context-other'),
              label: context.tr('product.other_details', '其它信息'),
              icon: Icons.tune_rounded,
              selected: widget.controller.context == AiChatContext.other,
              onTap: () => _selectContext(AiChatContext.other),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    final isProduct = widget.controller.context == AiChatContext.product;
    final suggestions = isProduct
        ? widget.selectedTarget.suggestions
        : widget.selectedOtherTarget.suggestions;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final suggestion in suggestions)
            _SuggestionChip(label: suggestion, onTap: () => _send(suggestion)),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.gray100)),
      ),
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_attachments.isNotEmpty) ...[
                SizedBox(
                  height: 68,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _attachments.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      return _ComposerAttachment(
                        key: Key('ai-chat-attachment-$index'),
                        attachment: _attachments[index],
                        onRemove: () => _removeAttachment(_attachments[index]),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    key: const Key('ai-chat-add-attachment'),
                    onPressed: widget.controller.isSending
                        ? null
                        : _pickAttachments,
                    tooltip: context.tr(
                      'ui.add_files_images_videos',
                      '添加文件、图片或视频',
                    ),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.add_rounded,
                      size: 21,
                      color: AppColors.textMuted,
                    ),
                  ),
                  IconButton(
                    key: const Key('ai-chat-add-folder'),
                    onPressed: widget.controller.isSending
                        ? null
                        : () => _pickAttachments(folder: true),
                    tooltip: context.tr('ui.add_folder', '添加文件夹'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 19,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 96),
                      child: TextField(
                        key: const Key('ai-chat-input'),
                        controller: _inputController,
                        minLines: 1,
                        maxLines: 3,
                        cursorColor: AppColors.purple,
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 13,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'ui.tell_ai_what_else',
                            '告诉 AI 还需要优化什么...',
                          ),
                          hintStyle: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 12,
                          ),
                          filled: true,
                          fillColor: AppColors.gray50,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.purple,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: IconButton.filled(
                      key: const Key('ai-chat-send'),
                      onPressed: widget.controller.isSending ? null : _send,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.purple600,
                        disabledBackgroundColor: AppColors.gray300,
                        foregroundColor: Colors.white,
                      ),
                      icon: widget.controller.isSending
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.arrow_upward_rounded, size: 18),
                      tooltip: context.tr('ui.send', '发送'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTargetBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.purple50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE9D5FF)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.center_focus_strong_rounded,
              size: 15,
              color: AppColors.purple600,
            ),
            const SizedBox(width: 7),
            Text(
              context.tr('ui.optimization_target', '当前优化目标'),
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _activeTargetLabel,
                key: const Key('ai-current-target'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.purple700,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContextButton extends StatelessWidget {
  const _ContextButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple50 : Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? const Color(0xFFC4B5FD) : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected ? AppColors.purple600 : AppColors.textFaint,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.purple700 : AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == AiChatRole.user;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 310),
          child: Column(
            crossAxisAlignment: isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (!isUser)
                Padding(
                  padding: EdgeInsets.only(left: 2, bottom: 4),
                  child: Text(
                    context.tr('ui.ai_assistant', 'AI 助手'),
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 9,
                    ),
                  ),
                ),
              if (message.targetLabel != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.purple50,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    context.l10n.isEnglish
                        ? 'Target: ${message.targetLabel}'
                        : '目标：${message.targetLabel}',
                    style: const TextStyle(
                      color: AppColors.purple700,
                      fontSize: 9,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isUser ? AppColors.purple600 : AppColors.gray50,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(12),
                    topRight: const Radius.circular(12),
                    bottomLeft: Radius.circular(isUser ? 12 : 3),
                    bottomRight: Radius.circular(isUser ? 3 : 12),
                  ),
                  border: isUser ? null : Border.all(color: AppColors.gray100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (message.attachments.isNotEmpty) ...[
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final attachment in message.attachments)
                            _MessageAttachment(attachment: attachment),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      message.text,
                      style: TextStyle(
                        color: isUser ? Colors.white : AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              if (message.changes.isNotEmpty) ...[
                const SizedBox(height: 7),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (final change in message.changes)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.green50,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_rounded,
                              size: 10,
                              color: AppColors.green600,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                change,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.green600,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposerAttachment extends StatelessWidget {
  const _ComposerAttachment({
    super.key,
    required this.attachment,
    required this.onRemove,
  });

  final PickedUpload attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    if (attachment.isImage) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.gray50,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.gray200),
            ),
            child: _AttachmentImage(
              bytes: attachment.bytes,
              previewUrl: attachment.previewUrl,
              fallbackSize: 20,
            ),
          ),
          Positioned(
            top: -5,
            right: -5,
            child: _RemoveAttachmentButton(
              key: Key('ai-chat-remove-${attachment.name}'),
              onTap: onRemove,
            ),
          ),
        ],
      );
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.fromLTRB(9, 7, 5, 7),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.blue50,
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Icon(
              Icons.description_outlined,
              size: 17,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attachment.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatFileSize(attachment.size),
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 8,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          _RemoveAttachmentButton(
            key: Key('ai-chat-remove-${attachment.name}'),
            onTap: onRemove,
            compact: true,
          ),
        ],
      ),
    );
  }
}

class _RemoveAttachmentButton extends StatelessWidget {
  const _RemoveAttachmentButton({
    super.key,
    required this.onTap,
    this.compact = false,
  });

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: compact ? 20 : 18,
        height: compact ? 20 : 18,
        decoration: BoxDecoration(
          color: compact ? Colors.transparent : AppColors.gray700,
          shape: BoxShape.circle,
          border: compact ? null : Border.all(color: Colors.white, width: 1.5),
        ),
        child: Icon(
          Icons.close_rounded,
          size: compact ? 14 : 11,
          color: compact ? AppColors.textFaint : Colors.white,
        ),
      ),
    );
  }
}

class _MessageAttachment extends StatelessWidget {
  const _MessageAttachment({required this.attachment});

  final AiChatAttachment attachment;

  @override
  Widget build(BuildContext context) {
    if (attachment.isImage) {
      return Container(
        width: 72,
        height: 72,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: _AttachmentImage(
          bytes: attachment.bytes,
          previewUrl: attachment.previewUrl,
          fallbackSize: 20,
          light: true,
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.description_outlined, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              attachment.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 9),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentImage extends StatelessWidget {
  const _AttachmentImage({
    required this.bytes,
    required this.previewUrl,
    required this.fallbackSize,
    this.light = false,
  });

  final Uint8List? bytes;
  final String? previewUrl;
  final double fallbackSize;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.image_outlined,
      size: fallbackSize,
      color: light ? Colors.white : AppColors.textFaint,
    );
    final imageBytes = bytes;
    if (imageBytes != null) {
      return Image.memory(
        imageBytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Center(child: fallback),
      );
    }
    if (previewUrl != null && previewUrl!.isNotEmpty) {
      return Image.network(
        previewUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Center(child: fallback),
      );
    }
    return Center(child: fallback);
  }
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.purple50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE9D5FF)),
        ),
        child: Text(
          label,
          style: const TextStyle(color: AppColors.purple700, fontSize: 10),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.gray50,
            borderRadius: BorderRadius.all(Radius.circular(12)),
            border: Border.fromBorderSide(BorderSide(color: AppColors.gray100)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: AppColors.purple,
                ),
              ),
              SizedBox(width: 7),
              Text(
                context.tr('ai.optimizing', '正在优化...'),
                style: const TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnlineDot extends StatelessWidget {
  const _OnlineDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: const BoxDecoration(
        color: AppColors.green,
        shape: BoxShape.circle,
      ),
    );
  }
}
