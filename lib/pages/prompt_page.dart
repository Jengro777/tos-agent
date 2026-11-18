import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../models/ai_response_schemas.dart';
import '../theme/app_theme.dart';
import '../widgets/prompt_document_view.dart';
import '../widgets/prompt_editor_dialog.dart';
import '../widgets/ui_kit.dart';

class PromptPage extends StatefulWidget {
  const PromptPage({
    super.key,
    required this.publishProductPrompt,
    required this.assistantPrompt,
    required this.onPublishProductSaved,
    required this.onAssistantSaved,
  });

  final String publishProductPrompt;
  final String assistantPrompt;
  final ValueChanged<String> onPublishProductSaved;
  final ValueChanged<String> onAssistantSaved;

  @override
  State<PromptPage> createState() => _PromptPageState();
}

enum _SystemPromptKind { publishProduct, assistant }

class _PromptPageState extends State<PromptPage> {
  late final TextEditingController _publishProductController;
  late final TextEditingController _assistantController;
  final Set<_SystemPromptKind> _dirtyKinds = {};
  _SystemPromptKind _activeKind = _SystemPromptKind.publishProduct;
  bool _previewMode = true;
  bool _showResponseJson = false;

  @override
  void initState() {
    super.initState();
    _publishProductController = TextEditingController(
      text: widget.publishProductPrompt,
    );
    _assistantController = TextEditingController(text: widget.assistantPrompt);
  }

  @override
  void didUpdateWidget(covariant PromptPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.publishProductPrompt != oldWidget.publishProductPrompt &&
        _publishProductController.text != widget.publishProductPrompt) {
      _publishProductController.text = widget.publishProductPrompt;
      _dirtyKinds.remove(_SystemPromptKind.publishProduct);
    }
    if (widget.assistantPrompt != oldWidget.assistantPrompt &&
        _assistantController.text != widget.assistantPrompt) {
      _assistantController.text = widget.assistantPrompt;
      _dirtyKinds.remove(_SystemPromptKind.assistant);
    }
  }

  @override
  void dispose() {
    _publishProductController.dispose();
    _assistantController.dispose();
    super.dispose();
  }

  TextEditingController get _controller {
    return _activeKind == _SystemPromptKind.publishProduct
        ? _publishProductController
        : _assistantController;
  }

  bool get _dirty => _dirtyKinds.contains(_activeKind);

  String get _defaultPrompt {
    return _activeKind == _SystemPromptKind.publishProduct
        ? defaultPublishProductSystemPrompt
        : defaultAssistantSystemPrompt;
  }

  String get _promptName {
    return _activeKind == _SystemPromptKind.publishProduct
        ? '发布商品系统 Prompt'
        : 'AI 优化助手系统 Prompt';
  }

  String get _promptSubtitle {
    return _activeKind == _SystemPromptKind.publishProduct
        ? '商品识别、SKU 安全、图片 brief 与结构化输出规则'
        : 'AI 优化助手的作用范围、修改边界与回复规则';
  }

  Map<String, dynamic> get _responseSchema {
    return _activeKind == _SystemPromptKind.publishProduct
        ? publishProductResponseJsonSchema
        : assistantResponseJsonSchema;
  }

  void _save() {
    if (_activeKind == _SystemPromptKind.publishProduct) {
      widget.onPublishProductSaved(_controller.text);
    } else {
      widget.onAssistantSaved(_controller.text);
    }
    setState(() => _dirtyKinds.remove(_activeKind));
    _showMessage('$_promptName 已保存');
  }

  void _restoreDefault() {
    setState(() {
      _controller.text = _defaultPrompt;
      _dirtyKinds.add(_activeKind);
    });
  }

  void _selectKind(_SystemPromptKind kind) {
    if (_activeKind == kind) return;
    setState(() => _activeKind = kind);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('prompt-page'),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const _PromptPageTopBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 720;
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      compact ? 16 : 24,
                      compact ? 18 : 24,
                      compact ? 16 : 24,
                      compact ? 16 : 20,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1600),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildHeading(),
                            const SizedBox(height: 18),
                            Expanded(child: _buildEditorCard()),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeading() {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '系统 Prompt',
              style: TextStyle(
                color: AppColors.textStrong,
                fontSize: 26,
                height: 1.2,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _dirty ? AppColors.amber50 : AppColors.green50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _dirty ? AppColors.amber200 : const Color(0xFFBBF7D0),
                ),
              ),
              child: Text(
                _dirty ? '有未保存修改' : '已同步',
                style: TextStyle(
                  color: _dirty ? AppColors.amber700 : AppColors.green600,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          _activeKind == _SystemPromptKind.publishProduct
              ? '维护发布商品时使用的系统规则；与用户 Prompt 和 AI 优化助手 Prompt 相互独立。'
              : '维护 AI 优化助手的行为边界，确保只修改用户选中的具体范围。',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 14),
        _SystemPromptTabs(
          activeKind: _activeKind,
          onSelected: _selectKind,
          publishDirty: _dirtyKinds.contains(_SystemPromptKind.publishProduct),
          assistantDirty: _dirtyKinds.contains(_SystemPromptKind.assistant),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final actions = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              key: const Key('prompt-page-reset'),
              label: '恢复默认',
              onPressed: _restoreDefault,
            ),
            const SizedBox(width: 10),
            AppButton(
              key: const Key('prompt-page-save'),
              label: '保存 Prompt',
              icon: Icons.check_rounded,
              variant: AppButtonVariant.primary,
              onPressed: _save,
            ),
          ],
        );
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, const SizedBox(height: 16), actions],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 20),
            actions,
          ],
        );
      },
    );
  }

  Widget _buildEditorCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.softBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 620;
              return Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.purple50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.terminal_rounded,
                      size: 16,
                      color: AppColors.purple600,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _promptName,
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _promptSubtitle,
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!compact) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gray50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.gray100),
                      ),
                      child: const Text(
                        'UTF-8 · 支持中文',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  TextButton.icon(
                    key: const Key('prompt-response-json-toggle'),
                    onPressed: () {
                      setState(() => _showResponseJson = !_showResponseJson);
                    },
                    icon: Icon(
                      _showResponseJson
                          ? Icons.arrow_back_rounded
                          : Icons.data_object_rounded,
                      size: 14,
                    ),
                    label: compact || _showResponseJson
                        ? const SizedBox.shrink()
                        : const Text('Response JSON'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.purple600,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  if (!_showResponseJson) ...[
                    const SizedBox(width: 6),
                    _PromptViewSwitch(
                      preview: _previewMode,
                      compact: compact,
                      onChanged: (preview) {
                        setState(() => _previewMode = preview);
                      },
                    ),
                  ],
                  const SizedBox(width: 10),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, value, _) {
                      return Text(
                        '${value.text.length} 字符',
                        style: const TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 10,
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _showResponseJson
                ? _ResponseJsonView(schema: _responseSchema)
                : _previewMode
                ? ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, value, _) {
                      return PromptDocumentView(text: value.text);
                    },
                  )
                : TextField(
                    key: const Key('prompt-page-editor'),
                    controller: _controller,
                    expands: true,
                    minLines: null,
                    maxLines: null,
                    onChanged: (_) {
                      if (!_dirty) {
                        setState(() => _dirtyKinds.add(_activeKind));
                      }
                    },
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontFamilyFallback: AppTheme.fontFallback,
                      fontSize: 14,
                      height: 1.72,
                      letterSpacing: 0.05,
                      color: AppColors.textStrong,
                    ),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.all(20),
                      filled: true,
                      fillColor: const Color(0xFFFCFCFD),
                      hintText: '输入或调整系统级规则...',
                      hintStyle: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 14,
                        height: 1.72,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.purple),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResponseJsonView extends StatelessWidget {
  const _ResponseJsonView({required this.schema});

  final Map<String, dynamic> schema;

  @override
  Widget build(BuildContext context) {
    final formatted = const JsonEncoder.withIndent('  ').convert(schema);
    return Container(
      key: const Key('prompt-response-json'),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              border: Border(bottom: BorderSide(color: AppColors.gray200)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.data_object_rounded,
                  size: 15,
                  color: AppColors.purple600,
                ),
                SizedBox(width: 7),
                Text(
                  'Response JSON Schema',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Spacer(),
                Text(
                  '请求时将强制锁定此 JSON 格式',
                  style: TextStyle(color: AppColors.textFaint, fontSize: 9),
                ),
              ],
            ),
          ),
          Expanded(
            child: SelectionArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: SelectableText(
                  formatted,
                  style: const TextStyle(
                    color: AppColors.gray700,
                    fontFamily: 'monospace',
                    fontFamilyFallback: AppTheme.fontFallback,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SystemPromptTabs extends StatelessWidget {
  const _SystemPromptTabs({
    required this.activeKind,
    required this.onSelected,
    required this.publishDirty,
    required this.assistantDirty,
  });

  final _SystemPromptKind activeKind;
  final ValueChanged<_SystemPromptKind> onSelected;
  final bool publishDirty;
  final bool assistantDirty;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.gray100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.gray200),
        ),
        child: Row(
          children: [
            Expanded(
              child: _SystemPromptTab(
                key: const Key('prompt-kind-publish'),
                icon: Icons.inventory_2_outlined,
                label: '发布商品',
                dirty: publishDirty,
                selected: activeKind == _SystemPromptKind.publishProduct,
                onTap: () => onSelected(_SystemPromptKind.publishProduct),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _SystemPromptTab(
                key: const Key('prompt-kind-assistant'),
                icon: Icons.auto_awesome_outlined,
                label: 'AI 优化助手',
                dirty: assistantDirty,
                selected: activeKind == _SystemPromptKind.assistant,
                onTap: () => onSelected(_SystemPromptKind.assistant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SystemPromptTab extends StatelessWidget {
  const _SystemPromptTab({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.dirty,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool dirty;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x10000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? AppColors.purple600 : AppColors.textFaint,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.purple700 : AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            if (dirty) ...[
              const SizedBox(width: 6),
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.amber,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PromptViewSwitch extends StatelessWidget {
  const _PromptViewSwitch({
    required this.preview,
    required this.compact,
    required this.onChanged,
  });

  final bool preview;
  final bool compact;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return IconButton(
        key: const Key('prompt-page-mode-toggle'),
        tooltip: preview ? '编辑 Prompt' : '预览 Prompt',
        onPressed: () => onChanged(!preview),
        visualDensity: VisualDensity.compact,
        icon: Icon(
          preview ? Icons.edit_outlined : Icons.visibility_outlined,
          size: 17,
          color: AppColors.purple600,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.gray100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PromptViewOption(
            key: const Key('prompt-page-preview-tab'),
            icon: Icons.visibility_outlined,
            label: '预览',
            selected: preview,
            onTap: () => onChanged(true),
          ),
          _PromptViewOption(
            key: const Key('prompt-page-edit-tab'),
            icon: Icons.edit_outlined,
            label: '编辑',
            selected: !preview,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _PromptViewOption extends StatelessWidget {
  const _PromptViewOption({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x0D000000),
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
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
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromptPageTopBar extends StatelessWidget {
  const _PromptPageTopBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 17,
            color: AppColors.purple600,
          ),
          SizedBox(width: 9),
          Text(
            '系统 Prompt',
            style: TextStyle(
              color: AppColors.textStrong,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          Spacer(),
          Text(
            '当前会话配置',
            style: TextStyle(color: AppColors.textFaint, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
