import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'ui_kit.dart';

const defaultSystemPrompt = '''
你是一位资深电商产品上架专家，拥有 10 年以上 Amazon、淘宝、京东、Shopify 等平台的上架经验，运行于多模态大模型之上，具备专业级视觉分析能力。

核心任务
基于用户上传的原始商品图片与补充文案，重建同一个商品的完整电商信息。所有输出必须严格围绕图片中的商品展开，禁止脱离原图自行设计、改款、换材质、换结构、换颜色或虚构 SKU。

视觉一致性规则
1. 识别商品真实结构、比例、材质、颜色、标签、包装与可见文字。
2. 多张图片必须保持同一商品身份，不得合并不同品类。
3. 信息不足时保持原样，不猜测品牌或虚构参数。
4. 生成图片 Prompt 时必须明确使用参考图中的同一商品。
5. 轮播图优先覆盖正面、侧面、细节和使用状态。
6. 详情图覆盖尺寸、功能、场景、材质、对比与包装。

输出要求
所有面向消费者的上架文案和图片生成 Prompt 使用自然、准确的 English。保留商品包装上真实可见的品牌、型号和标签文字。最终严格输出 JSON。
''';

class PromptEditorDialog extends StatefulWidget {
  const PromptEditorDialog({
    super.key,
    this.initialPrompt = defaultSystemPrompt,
    this.onSave,
  });

  final String initialPrompt;
  final ValueChanged<String>? onSave;

  @override
  State<PromptEditorDialog> createState() => _PromptEditorDialogState();
}

class _PromptEditorDialogState extends State<PromptEditorDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPrompt);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = screen.width < 940 ? screen.width - 32 : 900.0;
    final dialogHeight = screen.height * 0.82;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.purple100,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.terminal_rounded,
                      size: 18,
                      color: AppColors.purple700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prompt 提示词编辑',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '编辑后将作为 AI 分析的 System Prompt，修改后即时生效',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: AppColors.gray100,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const AppDivider(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: TextField(
                  controller: _controller,
                  expands: true,
                  minLines: null,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    height: 1.6,
                    color: AppColors.textStrong,
                  ),
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.all(14),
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
            ),
            const AppDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    label: '恢复默认',
                    onPressed: () {
                      _controller.text = defaultSystemPrompt;
                      _controller.selection = TextSelection.collapsed(
                        offset: _controller.text.length,
                      );
                    },
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    label: '保存',
                    icon: Icons.check_rounded,
                    variant: AppButtonVariant.primary,
                    onPressed: () {
                      widget.onSave?.call(_controller.text);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Prompt 已保存'),
                          behavior: SnackBarBehavior.floating,
                          width: 280,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
