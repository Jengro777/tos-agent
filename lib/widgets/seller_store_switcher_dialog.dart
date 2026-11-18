import 'package:material_ui/material_ui.dart';

import '../models/seller_account.dart';
import '../services/seller_auth_service.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

class SellerStoreSwitcherDialog extends StatefulWidget {
  const SellerStoreSwitcherDialog({
    super.key,
    required this.authService,
    required this.stores,
    required this.activeStoreKey,
    required this.onSelect,
    required this.onLogout,
    required this.onLoggedIn,
  });

  final SellerAuthService authService;
  final List<SellerSession> stores;
  final String? activeStoreKey;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onLogout;
  final ValueChanged<SellerSession> onLoggedIn;

  @override
  State<SellerStoreSwitcherDialog> createState() =>
      _SellerStoreSwitcherDialogState();
}

class _SellerStoreSwitcherDialogState extends State<SellerStoreSwitcherDialog> {
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  bool _showLogin = false;
  bool _loggingIn = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: widget.authService.environment.defaultUsername,
    );
    _passwordController = TextEditingController(
      text: widget.authService.environment.defaultPassword,
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loggingIn) return;
    setState(() {
      _loggingIn = true;
      _error = null;
    });
    try {
      final session = await widget.authService.login(
        _usernameController.text,
        _passwordController.text,
      );
      if (!mounted) return;
      widget.onLoggedIn(session);
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loggingIn = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: screenHeight - 48,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _showLogin ? _buildLogin() : _buildStoreList(),
        ),
      ),
    );
  }

  Widget _buildStoreList() {
    final active = _activeSession;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DialogHeader(
          icon: Icons.storefront_outlined,
          title: '店铺切换',
          subtitle: active == null ? '请先登录店铺账号' : '当前操作仅作用于选中的店铺',
          onClose: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 14),
        _EnvironmentBanner(environment: widget.authService.environment),
        const SizedBox(height: 14),
        Flexible(
          child: widget.stores.isEmpty
              ? Container(
                  key: const Key('store-empty-state'),
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  decoration: BoxDecoration(
                    color: AppColors.gray50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.gray100),
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_business_outlined,
                        size: 24,
                        color: AppColors.textFaint,
                      ),
                      SizedBox(height: 7),
                      Text(
                        '暂无已登录店铺',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.stores.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 7),
                  itemBuilder: (context, index) {
                    final store = widget.stores[index];
                    final selected = store.key == widget.activeStoreKey;
                    return _StoreOption(
                      key: Key('store-option-${store.key}'),
                      store: store,
                      selected: selected,
                      onLogout: widget.stores.length > 1
                          ? () {
                              widget.onLogout(store.key);
                              Navigator.of(context).pop();
                            }
                          : null,
                      onTap: () {
                        widget.onSelect(store.key);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
        ),
        const SizedBox(height: 14),
        AppButton(
          key: const Key('store-login-open'),
          label: '添加新店铺',
          icon: Icons.add_business_rounded,
          onPressed: () {
            setState(() {
              _showLogin = true;
              _error = null;
            });
          },
        ),
        if (active != null && widget.stores.length == 1) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('store-logout'),
            onPressed: () {
              widget.onLogout(active.key);
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: Text('退出 ${active.username}'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.red,
              padding: const EdgeInsets.symmetric(vertical: 11),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLogin() {
    final environment = widget.authService.environment;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DialogHeader(
            icon: Icons.login_rounded,
            title: '添加新店铺',
            subtitle: '登录后可随时切换，发布操作只使用当前店铺 Token',
            onClose: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 14),
          _EnvironmentBanner(environment: environment),
          const SizedBox(height: 16),
          const FieldLabel('店铺账号', required: true),
          AppTextField(
            key: const Key('store-login-username'),
            controller: _usernameController,
            hint: '请输入店铺账号',
            autofocus: true,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          const FieldLabel('密码', required: true),
          AppTextField(
            key: const Key('store-login-password'),
            controller: _passwordController,
            hint: '请输入密码',
            obscureText: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _login(),
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('store-login-status'),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: _error == null
                  ? AppColors.gray50
                  : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _error == null
                    ? AppColors.gray100
                    : const Color(0xFFFECACA),
              ),
            ),
            child: Text(
              _loggingIn
                  ? '正在连接店铺服务...'
                  : _error ??
                        (environment.isTest
                            ? '开发模式使用测试店铺，可直接使用当前测试账号'
                            : '正式环境账号仅保存在当前会话'),
              style: TextStyle(
                color: _error == null ? AppColors.textMuted : AppColors.red,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          AppButton(
            key: const Key('store-login-submit'),
            label: _loggingIn ? '登录中...' : '登录店铺',
            icon: Icons.login_rounded,
            onPressed: _loggingIn ? null : _login,
            variant: AppButtonVariant.primary,
          ),
          const SizedBox(height: 7),
          TextButton(
            key: const Key('store-login-back'),
            onPressed: _loggingIn
                ? null
                : () {
                    setState(() {
                      _showLogin = false;
                      _error = null;
                    });
                  },
            child: const Text('返回店铺列表'),
          ),
        ],
      ),
    );
  }

  SellerSession? get _activeSession {
    for (final store in widget.stores) {
      if (store.key == widget.activeStoreKey) return store;
    }
    return null;
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onClose,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.purple50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.purple600),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('store-dialog-close'),
          onPressed: onClose,
          tooltip: '关闭',
          visualDensity: VisualDensity.compact,
          icon: const Icon(
            Icons.close_rounded,
            size: 18,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _EnvironmentBanner extends StatelessWidget {
  const _EnvironmentBanner({required this.environment});

  final SellerEnvironment environment;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: environment.isTest ? AppColors.amber50 : AppColors.green50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: environment.isTest
              ? AppColors.amber200
              : const Color(0xFFBBF7D0),
        ),
      ),
      child: Row(
        children: [
          Icon(
            environment.isTest
                ? Icons.science_outlined
                : Icons.verified_outlined,
            size: 14,
            color: environment.isTest ? AppColors.amber700 : AppColors.green600,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              environment.isTest ? '测试环境 · 开发和联调专用' : '正式环境 · Release 构建使用',
              style: TextStyle(
                color: environment.isTest
                    ? AppColors.amber700
                    : AppColors.green600,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreOption extends StatelessWidget {
  const _StoreOption({
    super.key,
    required this.store,
    required this.selected,
    required this.onTap,
    this.onLogout,
  });

  final SellerSession store;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.purple50 : Colors.white,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.purple100 : AppColors.gray200,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.storefront_outlined,
                size: 17,
                color: selected ? AppColors.purple600 : AppColors.textFaint,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.username,
                      style: TextStyle(
                        color: selected
                            ? AppColors.purple700
                            : AppColors.textStrong,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${store.site} · ${store.environment.label}',
                      style: const TextStyle(
                        color: AppColors.textFaint,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Text(
                  '当前店铺',
                  style: TextStyle(
                    color: AppColors.purple600,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (onLogout != null) ...[
                const SizedBox(width: 5),
                TextButton(
                  key: Key('store-logout-${store.key}'),
                  onPressed: onLogout,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.red,
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    '退出',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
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
