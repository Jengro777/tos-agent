part of '../app_shell_page.dart';

class _WorkspaceAccountMenu extends StatelessWidget {
  const _WorkspaceAccountMenu({
    required this.activeStore,
    required this.onManageStores,
    required this.onOpenPrompt,
    required this.onOpenModel,
    required this.language,
    required this.onLanguageChanged,
  });

  final SellerSession? activeStore;
  final VoidCallback onManageStores;
  final VoidCallback onOpenPrompt;
  final VoidCallback onOpenModel;
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      key: const Key('workspace-account-menu'),
      alignmentOffset: const Offset(0, -8),
      clipBehavior: Clip.none,
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Colors.white),
        surfaceTintColor: WidgetStatePropertyAll(Colors.white),
        elevation: WidgetStatePropertyAll(8),
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 8)),
        minimumSize: WidgetStatePropertyAll(Size(258, 0)),
        maximumSize: WidgetStatePropertyAll(Size(258, double.infinity)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      menuChildren: [
        SizedBox(
          width: 258,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: _WorkspaceMenuHeader(activeStore: activeStore),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Divider(height: 1, color: AppColors.gray200),
        ),
        const SizedBox(height: 8),
        _WorkspaceMenuActionButton(
          itemKey: const Key('workspace-menu-stores'),
          onPressed: onManageStores,
          child: _WorkspaceMenuItem(
            icon: Icons.storefront_rounded,
            label: context.tr('store.switch', '店铺切换'),
            iconKey: const Key('workspace-menu-store-icon'),
          ),
        ),
        _WorkspaceMenuActionButton(
          itemKey: const Key('workspace-menu-prompt'),
          onPressed: onOpenPrompt,
          child: _WorkspaceMenuItem(
            icon: Icons.terminal_rounded,
            label: context.tr('prompt.system', '系统 Prompt'),
          ),
        ),
        _WorkspaceMenuActionButton(
          itemKey: const Key('workspace-menu-model'),
          onPressed: onOpenModel,
          child: _WorkspaceMenuItem(
            icon: Icons.memory_rounded,
            label: context.tr('model.settings', '模型设置'),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Divider(height: 1, color: AppColors.gray200),
        ),
        for (final option in AppLanguage.values)
          _WorkspaceMenuActionButton(
            itemKey: Key('workspace-language-${option.code}'),
            onPressed: () => onLanguageChanged(option),
            child: _WorkspaceMenuItem(
              icon: option == language
                  ? Icons.language_rounded
                  : Icons.translate_rounded,
              label: option.label,
            ),
          ),
      ],
      builder: (context, controller, child) {
        return Semantics(
          button: true,
          label: context.tr('ui.open_store_workspace_menu', '打开店铺与工作台菜单'),
          child: InkWell(
            onTap: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: _StoreSwitcherCard(activeStore: activeStore),
          ),
        );
      },
    );
  }
}

class _WorkspaceMenuActionButton extends StatelessWidget {
  const _WorkspaceMenuActionButton({
    required this.itemKey,
    required this.onPressed,
    required this.child,
  });

  final Key itemKey;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MenuItemButton(
      key: itemKey,
      onPressed: onPressed,
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(258, 48)),
        padding: WidgetStatePropertyAll(EdgeInsets.zero),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        overlayColor: WidgetStatePropertyAll(AppColors.gray50),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
          ),
        ),
      ),
      child: Container(
        width: 242,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: child,
      ),
    );
  }
}

class _WorkspaceMenuHeader extends StatelessWidget {
  const _WorkspaceMenuHeader({required this.activeStore});

  final SellerSession? activeStore;

  @override
  Widget build(BuildContext context) {
    final store = activeStore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SellerStoreLogo(
              imageUrl: store?.displayStoreLogoUrl,
              size: 34,
              fallbackIcon: store == null
                  ? Icons.person_outline_rounded
                  : Icons.storefront_rounded,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store?.displayStoreName ??
                        context.tr('ui.local_workspace', '本地工作区'),
                    key: const Key('workspace-store-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    store == null
                        ? context.tr('ui.no_store_signed', '尚未登录店铺')
                        : '${context.tr('ui.store', '当前店铺')} · ${store.tradeTypeLabel}',
                    style: const TextStyle(
                      color: AppColors.textFaint,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.unfold_less_rounded,
              size: 15,
              color: AppColors.textFaint,
            ),
          ],
        ),
        if (store != null) ...[
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.gray50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.gray100),
            ),
            child: Column(
              children: [
                _WorkspaceStoreMetaLine(
                  label: context.tr('ui.account', '登录账号'),
                  value: store.displayLoginAccount,
                ),
                if (store.displayStoreCode != null) ...[
                  const SizedBox(height: 4),
                  _WorkspaceStoreMetaLine(
                    label: context.tr('ui.store_code', '店铺编码'),
                    value: store.displayStoreCode!,
                  ),
                ],
                if (store.displayStoreId != null) ...[
                  const SizedBox(height: 4),
                  _WorkspaceStoreMetaLine(
                    label: context.tr('ui.store_id', '店铺 ID'),
                    value: store.displayStoreId!,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WorkspaceStoreMetaLine extends StatelessWidget {
  const _WorkspaceStoreMetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textFaint, fontSize: 8),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: Key('workspace-store-$label'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkspaceMenuItem extends StatelessWidget {
  const _WorkspaceMenuItem({
    required this.icon,
    required this.label,
    this.iconKey,
  });

  final IconData icon;
  final String label;
  final Key? iconKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, key: iconKey, size: 17, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _StoreSwitcherCard extends StatelessWidget {
  const _StoreSwitcherCard({required this.activeStore});

  final SellerSession? activeStore;

  @override
  Widget build(BuildContext context) {
    final store = activeStore;
    return Ink(
      key: const Key('store-switcher-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: store == null ? AppColors.gray100 : AppColors.green50,
        ),
      ),
      child: Row(
        children: [
          SellerStoreLogo(
            imageUrl: store?.displayStoreLogoUrl,
            size: 32,
            fallbackIcon: store == null
                ? Icons.person_outline_rounded
                : Icons.storefront_rounded,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store?.displayStoreName ??
                      context.tr('ui.local_workspace', '本地工作区'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.gray700,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  store == null
                      ? context.tr('ui.sign_store', '点击登录店铺')
                      : '${store.tradeTypeLabel} · ${store.displayLoginAccount}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.unfold_more_rounded,
            size: 15,
            color: AppColors.textFaint,
          ),
        ],
      ),
    );
  }
}
