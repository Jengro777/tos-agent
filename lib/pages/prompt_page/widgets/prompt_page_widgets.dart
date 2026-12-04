part of '../prompt_page.dart';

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
            child: Row(
              children: [
                const Icon(
                  Icons.data_object_rounded,
                  size: 15,
                  color: AppColors.purple600,
                ),
                const SizedBox(width: 7),
                const Text(
                  'Response JSON Schema',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  context.tr(
                    'ui.requests_locked_json_format',
                    '请求时将强制锁定此 JSON 格式',
                  ),
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 9,
                  ),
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
                label: context.tr('workspace.publish', '发布商品'),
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
                label: context.tr('ui.ai_optimization_assistant', 'AI 优化助手'),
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
        tooltip: preview
            ? context.tr('prompt.edit', '编辑 Prompt')
            : context.tr('prompt.preview', '预览 Prompt'),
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
            label: context.tr('common.preview', '预览'),
            selected: preview,
            onTap: () => onChanged(true),
          ),
          _PromptViewOption(
            key: const Key('prompt-page-edit-tab'),
            icon: Icons.edit_outlined,
            label: context.tr('common.edit', '编辑'),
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
      child: Row(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            size: 17,
            color: AppColors.purple600,
          ),
          const SizedBox(width: 9),
          Text(
            context.tr('prompt.system', '系统 Prompt'),
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          Text(
            context.tr('prompt.current_session', '当前会话配置'),
            style: const TextStyle(color: AppColors.textFaint, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
