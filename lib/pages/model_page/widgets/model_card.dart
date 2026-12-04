part of '../model_page.dart';

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    super.key,
    required this.config,
    required this.showApiKey,
    required this.isTesting,
    required this.balanceValue,
    required this.isRefreshingBalance,
    required this.testMessage,
    required this.testSucceeded,
    required this.onToggleApiKey,
    required this.onTest,
    required this.onRefreshBalance,
    required this.onModelChanged,
    required this.onSetDefault,
    required this.onRemove,
  });

  final _ModelConfig config;
  final bool showApiKey;
  final bool isTesting;
  final String balanceValue;
  final bool isRefreshingBalance;
  final _ModelTestResult? testMessage;
  final bool testSucceeded;
  final VoidCallback onToggleApiKey;
  final VoidCallback onTest;
  final VoidCallback onRefreshBalance;
  final ValueChanged<String> onModelChanged;
  final VoidCallback onSetDefault;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: config.isDefault ? const Color(0xFFD8D4FE) : AppColors.gray200,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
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
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: config.supplier.iconBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  config.supplier.icon,
                  color: AppColors.textStrong,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: PopupMenuButton<String>(
                            key: Key('model-selector-${config.id}'),
                            tooltip: context.tr('ui.switch_model', '切换模型'),
                            initialValue: config.modelName,
                            onSelected: onModelChanged,
                            color: Colors.white,
                            surfaceTintColor: Colors.white,
                            itemBuilder: (context) => [
                              for (
                                var index = 0;
                                index < config.availableModels.length;
                                index++
                              )
                                PopupMenuItem(
                                  key: Key('model-choice-${config.id}-$index'),
                                  value: config.availableModels[index],
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          config.availableModels[index],
                                        ),
                                      ),
                                      if (config.modelName ==
                                          config.availableModels[index])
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
                                    config.modelName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textStrong,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 17,
                                  color: AppColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (config.isDefault) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.purple50,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              context.tr('ui.default', '默认'),
                              style: const TextStyle(
                                color: AppColors.purple700,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${context.localizeFallback(config.supplier.label)} · '
                      '${context.localizeFallback(config.credentialLabel)}',
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _ConnectedBadge(managed: config.managed),
              const SizedBox(width: 6),
              if (!config.isDefault || !config.managed)
                PopupMenuButton<String>(
                  key: const Key('model-card-actions'),
                  tooltip: context.tr('ui.model_actions', '模型操作'),
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                  onSelected: (value) {
                    if (value == 'default') onSetDefault();
                    if (value == 'remove') onRemove();
                  },
                  itemBuilder: (context) => [
                    if (!config.isDefault)
                      PopupMenuItem(
                        value: 'default',
                        child: Text(context.tr('ui.set_default', '设为默认模型')),
                      ),
                    if (!config.managed)
                      PopupMenuItem(
                        value: 'remove',
                        child: Text(
                          context.tr('ui.remove_model', '移除模型'),
                          style: const TextStyle(color: AppColors.red),
                        ),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 18),
          const AppDivider(color: AppColors.gray100),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final details = _ModelMetadata(
                label: 'API Key',
                value: config.managed
                    ? context.l10n.isEnglish
                          ? '${context.localizeFallback(config.supplier.label)} system key · '
                                'Encrypted, hidden'
                          : '${config.supplier.label} 系统密钥 · 加密不可见'
                    : showApiKey
                    ? '${context.localizeFallback(config.credentialLabel)} · '
                          '${config.apiKey}'
                    : '${context.localizeFallback(config.credentialLabel)} · '
                          '${_maskedApiKey(config.apiKey)}',
                trailing: config.managed
                    ? const Icon(
                        Icons.lock_rounded,
                        size: 15,
                        color: AppColors.green600,
                      )
                    : IconButton(
                        key: const Key('toggle-model-api-key'),
                        onPressed: onToggleApiKey,
                        tooltip: showApiKey
                            ? context.tr('ui.hide_api_key', '隐藏 API Key')
                            : context.tr('ui.show_api_key', '显示 API Key'),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          showApiKey
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 17,
                          color: AppColors.textMuted,
                        ),
                      ),
              );
              final protocol = _ModelMetadata(
                label: context.tr('ui.api_protocol', '接口协议'),
                value: config.supplier == _ModelSupplier.gemini
                    ? 'Gemini API'
                    : 'OpenAI Compatible',
              );
              final balance = _ModelMetadata(
                label: context.tr('ui.account_balance', '账户余额'),
                value: context.localizeFallback(balanceValue),
                trailing: config.managed
                    ? IconButton(
                        key: Key('refresh-model-balance-${config.id}'),
                        onPressed: isRefreshingBalance
                            ? null
                            : onRefreshBalance,
                        tooltip: context.tr('ui.refresh_balance', '刷新余额'),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        icon: isRefreshingBalance
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.6,
                                  color: AppColors.textFaint,
                                ),
                              )
                            : const Icon(
                                Icons.refresh_rounded,
                                size: 15,
                                color: AppColors.textFaint,
                              ),
                      )
                    : null,
              );
              if (constraints.maxWidth < 620) {
                return Column(
                  children: [
                    details,
                    const SizedBox(height: 14),
                    protocol,
                    const SizedBox(height: 14),
                    balance,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: details),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: protocol),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: balance),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          const AppDivider(color: AppColors.gray100),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('model.capabilities', '模型能力'),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                context.tr('ui.capabilities_depend_dc9395', '能力以实际模型为准'),
                style: TextStyle(
                  color: AppColors.textFaint.withValues(alpha: 0.9),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ModelCapabilityWrap(
            capabilities: _modelCapabilities(config.supplier, config.modelName),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (testMessage != null) ...[
                Icon(
                  testSucceeded
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  size: 14,
                  color: testSucceeded ? AppColors.green600 : AppColors.red,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    context.localizeFallback(testMessage!.message),
                    style: TextStyle(
                      color: testSucceeded ? AppColors.green600 : AppColors.red,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              const SizedBox(width: 12),
              AppButton(
                key: Key('test-connected-model-${config.id}'),
                label: isTesting
                    ? config.managed
                          ? context.tr('ui.checking', '检查中...')
                          : context.tr('ui.testing', '测试中...')
                    : config.managed
                    ? context.tr('ui.test_system_model', '测试系统模型')
                    : context.tr('ui.test_connection', '测试连接'),
                icon: isTesting
                    ? null
                    : config.managed
                    ? Icons.cloud_done_outlined
                    : Icons.wifi_tethering_rounded,
                onPressed: isTesting ? null : onTest,
                variant: AppButtonVariant.secondary,
                small: true,
                trailing: isTesting
                    ? const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: AppColors.textFaint,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModelCapabilityWrap extends StatelessWidget {
  const _ModelCapabilityWrap({required this.capabilities});

  final List<_ModelCapability> capabilities;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final capability in capabilities)
          _ModelCapabilityChip(capability: capability),
      ],
    );
  }
}

class _ModelCapabilityChip extends StatelessWidget {
  const _ModelCapabilityChip({required this.capability});

  final _ModelCapability capability;

  @override
  Widget build(BuildContext context) {
    final supported = capability.isSupported;
    final foreground = supported ? AppColors.green600 : AppColors.textFaint;
    final background = supported ? AppColors.green50 : AppColors.gray50;
    final border = supported ? const Color(0xFFBBF7D0) : AppColors.gray200;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 7, 10, 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            supported ? Icons.check_circle_rounded : Icons.block_rounded,
            size: 14,
            color: foreground,
          ),
          const SizedBox(width: 6),
          Text(
            context.localizeFallback(capability.label),
            style: TextStyle(
              color: supported ? AppColors.textSecondary : AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            context.localizeFallback(capability.statusLabel),
            style: TextStyle(
              color: foreground,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelMetadata extends StatelessWidget {
  const _ModelMetadata({
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.localizeFallback(label),
          style: const TextStyle(
            color: AppColors.textFaint,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                context.localizeFallback(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            trailing ?? const SizedBox.shrink(),
          ],
        ),
      ],
    );
  }
}

class _ConnectedBadge extends StatelessWidget {
  const _ConnectedBadge({required this.managed});

  final bool managed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.green50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            managed ? Icons.lock_rounded : Icons.check_circle_rounded,
            size: 12,
            color: AppColors.green600,
          ),
          const SizedBox(width: 4),
          Text(
            managed
                ? context.tr('ui.system_managed', '系统托管')
                : context.tr('ui.connected', '已连接'),
            style: const TextStyle(
              color: AppColors.green600,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
