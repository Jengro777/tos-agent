import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/prompt_editor_dialog.dart';
import '../widgets/ui_kit.dart';

class PromptPage extends StatefulWidget {
  const PromptPage({
    super.key,
    required this.initialPrompt,
    required this.onSaved,
  });

  final String initialPrompt;
  final ValueChanged<String> onSaved;

  @override
  State<PromptPage> createState() => _PromptPageState();
}

class _PromptPageState extends State<PromptPage> {
  late final TextEditingController _controller;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPrompt);
  }

  @override
  void didUpdateWidget(covariant PromptPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPrompt != oldWidget.initialPrompt &&
        _controller.text != widget.initialPrompt) {
      _controller.text = widget.initialPrompt;
      _dirty = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    widget.onSaved(_controller.text);
    setState(() => _dirty = false);
    _showMessage('Prompt 已保存，将用于后续 AI 分析');
  }

  void _restoreDefault() {
    setState(() {
      _controller.text = defaultSystemPrompt;
      _dirty = true;
    });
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
        const Text(
          '维护全局 System Prompt，保存后自动应用于商品分析；发布页中的 Prompt 为用户级补充。',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13),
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
          Row(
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
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'System Prompt',
                    style: TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '商品视觉分析与结构化输出规则',
                    style: TextStyle(color: AppColors.textFaint, fontSize: 9),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
              const SizedBox(width: 9),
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
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TextField(
              key: const Key('prompt-page-editor'),
              controller: _controller,
              expands: true,
              minLines: null,
              maxLines: null,
              onChanged: (_) {
                if (!_dirty) setState(() => _dirty = true);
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
