part of '../product_publisher_page.dart';

class _PublisherModelOption {
  const _PublisherModelOption({
    required this.model,
    required this.provider,
    required this.credential,
    this.recommendedRank,
  });

  final String model;
  final String provider;
  final String credential;
  final int? recommendedRank;

  bool get isRecommended => recommendedRank != null;
}

class _DeepSeekTextOnlyDialog extends StatelessWidget {
  const _DeepSeekTextOnlyDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('deepseek-text-only-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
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
                      color: AppColors.purple50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.text_fields_rounded,
                      size: 20,
                      color: AppColors.purple600,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'ui.use_deepseek_text_only',
                            '使用 DeepSeek 仅生成文案？',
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
                            'ui.deepseek_can_d77c22',
                            'DeepSeek 支持媒体理解，但仅输出文案',
                          ),
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.purple50,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: const Color(0xFFE9D5FF)),
                ),
                child: Text(
                  context.localizeFallback(
                    '确认后可根据商品文字和图片素材生成名称、标题、卖点、描述、属性及 SKU 文案；'
                    'DeepSeek 不会生成图片、详情图和视频，也不能执行图片或视频生成适配。'
                    '图片与视频需要后续手动补充，或切换支持媒体生成的模型。',
                  ),
                  style: const TextStyle(
                    color: AppColors.purple700,
                    fontSize: 11,
                    height: 1.6,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('deepseek-text-only-cancel'),
                    label: context.tr('common.cancel', '取消'),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('deepseek-text-only-confirm'),
                    label: context.tr('ui.continue_text_only', '知悉，仅生成文案'),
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

class _GenerationCapabilityDialog extends StatelessWidget {
  const _GenerationCapabilityDialog({required this.capabilities});

  final ModelCapabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final unsupported = capabilities.unsupportedGenerationCapabilities;
    final unsupportedLabels = [
      for (final item in unsupported) context.localizeFallback(item),
    ];
    final unsupportedText = context.l10n.isEnglish
        ? unsupportedLabels.join(' and ')
        : unsupported.join('、');
    return Dialog(
      key: const Key('model-capability-confirm-dialog'),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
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
                      color: AppColors.amber50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      size: 20,
                      color: AppColors.amber700,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.isEnglish
                              ? 'The current model does not support '
                                    '$unsupportedText generation'
                              : unsupported.length == 2
                              ? '当前模型不支持图片和视频生成'
                              : '当前模型不支持$unsupportedText',
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${capabilities.model} · ${capabilities.provider}',
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amber50,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.amber200),
                ),
                child: Text(
                  context.l10n.isEnglish
                      ? 'The current model cannot generate $unsupportedText. '
                            'Product copy, structured data and image briefs can '
                            'still be generated, but no images or video will be '
                            'produced.'
                      : '当前模型无法生成$unsupportedText。继续后仍可生成商品文案、结构化数据和图片 brief，但不会直接生成对应图片或视频。',
                  style: const TextStyle(
                    color: AppColors.amber700,
                    fontSize: 11,
                    height: 1.55,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                context.tr(
                  'ui.cancel_switch_eb99af',
                  '你可以取消并切换支持生成能力的模型，或确认继续当前流程。',
                ),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  AppButton(
                    key: const Key('model-capability-cancel'),
                    label: context.tr('common.cancel', '取消'),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    key: const Key('model-capability-confirm'),
                    label: context.tr('ui.continue_anyway', '仍然继续'),
                    icon: Icons.arrow_forward_rounded,
                    variant: AppButtonVariant.primary,
                    onPressed: () => Navigator.of(context).pop(true),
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
