import 'package:material_ui/material_ui.dart';

import '../app_version.dart';
import '../models/seller_account.dart';
import '../services/client_download_service.dart';
import '../services/seller_auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/client_download_dialog.dart';
import '../widgets/seller_login_form.dart';

class GlobalLoginPage extends StatefulWidget {
  const GlobalLoginPage({
    super.key,
    required this.authService,
    required this.clientDownloadService,
    required this.onLoggedIn,
  });

  final SellerAuthService authService;
  final ClientDownloadService clientDownloadService;
  final ValueChanged<SellerSession> onLoggedIn;

  @override
  State<GlobalLoginPage> createState() => _GlobalLoginPageState();
}

class _GlobalLoginPageState extends State<GlobalLoginPage> {
  void _openClientDownload() {
    ClientDownloadDialog.show(context, service: widget.clientDownloadService);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('global-login-page'),
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: _LoginBackdrop()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final showBrandPanel = constraints.maxWidth >= 980;
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 32,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1080),
                      child: showBrandPanel
                          ? Row(
                              children: [
                                Expanded(
                                  flex: 11,
                                  child: _LoginBrandPanel(
                                    onDownloadClient: _openClientDownload,
                                  ),
                                ),
                                const SizedBox(width: 72),
                                Expanded(
                                  flex: 9,
                                  child: _LoginCard(
                                    authService: widget.authService,
                                    onLoggedIn: widget.onLoggedIn,
                                    onDownloadClient: _openClientDownload,
                                  ),
                                ),
                              ],
                            )
                          : ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 430),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const _CompactBrandHeader(),
                                  const SizedBox(height: 14),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: _LoginDownloadAction(
                                      onPressed: _openClientDownload,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  _LoginCard(
                                    authService: widget.authService,
                                    onLoggedIn: widget.onLoggedIn,
                                    onDownloadClient: _openClientDownload,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFBF8FF), Color(0xFFF8FAFC), Color(0xFFF5F3FF)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: -130,
              top: -160,
              child: _GlowOrb(
                size: 410,
                color: AppColors.purple.withValues(alpha: 0.09),
              ),
            ),
            Positioned(
              right: -90,
              bottom: -180,
              child: _GlowOrb(
                size: 460,
                color: AppColors.blue.withValues(alpha: 0.06),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _CompactBrandHeader extends StatelessWidget {
  const _CompactBrandHeader();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        _BrandIcon(size: 42),
        SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Tospino Agent',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(width: 8),
                _LoginVersionBadge(),
              ],
            ),
            SizedBox(height: 2),
            Text(
              'tospino智能工作台',
              style: TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }
}

class _LoginBrandPanel extends StatelessWidget {
  const _LoginBrandPanel({required this.onDownloadClient});

  final VoidCallback onDownloadClient;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Row(
          children: [
            _BrandIcon(size: 48),
            SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Tospino Agent',
                      style: TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    SizedBox(width: 9),
                    _LoginVersionBadge(),
                  ],
                ),
                SizedBox(height: 2),
                Text(
                  'tospino智能工作台',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 58),
        const Text(
          '让商品发布\n更专注、更高效',
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: 42,
            height: 1.16,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.2,
          ),
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 470),
          child: const Text(
            '登录店铺账号后进入工作台，统一使用当前店铺的发布权限和商品数据。',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 15,
              height: 1.7,
            ),
          ),
        ),
        const SizedBox(height: 38),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _FeaturePill(icon: Icons.verified_user_outlined, label: '店铺级权限'),
            _FeaturePill(icon: Icons.auto_awesome_outlined, label: 'AI 商品优化'),
            _FeaturePill(icon: Icons.cloud_done_outlined, label: '安全会话'),
          ],
        ),
        const SizedBox(height: 24),
        _LoginDownloadAction(onPressed: onDownloadClient),
      ],
    );
  }
}

class _LoginDownloadAction extends StatelessWidget {
  const _LoginDownloadAction({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: const Key('login-client-download'),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: AppColors.purple700,
        backgroundColor: AppColors.purple50,
        shape: const StadiumBorder(),
      ),
      icon: const Icon(Icons.download_rounded, size: 15),
      label: const Text(
        '下载客户端',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.purple600),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandIcon extends StatelessWidget {
  const _BrandIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.textStrong,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppColors.textStrong.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        size: size * 0.46,
        color: Colors.white,
      ),
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.authService,
    required this.onLoggedIn,
    required this.onDownloadClient,
  });

  final SellerAuthService authService;
  final ValueChanged<SellerSession> onLoggedIn;
  final VoidCallback onDownloadClient;

  @override
  Widget build(BuildContext context) {
    final environment = authService.environment;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          key: const Key('global-login-card'),
          padding: const EdgeInsets.fromLTRB(28, 28, 28, 25),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white),
            boxShadow: const [
              BoxShadow(
                color: Color(0x160F172A),
                blurRadius: 40,
                offset: Offset(0, 18),
              ),
              BoxShadow(
                color: Color(0x0A7C3AED),
                blurRadius: 70,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.purple50,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        size: 19,
                        color: AppColors.purple600,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '店铺登录',
                            style: TextStyle(
                              color: AppColors.textStrong,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            '登录后进入tospino智能工作台',
                            style: TextStyle(
                              color: AppColors.textFaint,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 22),
                SellerLoginForm(
                  authService: authService,
                  keyPrefix: 'global-login',
                  passwordSubmitLabel: '登录并进入工作台',
                  idleMessage: '请使用有商品发布权限的店铺账号登录',
                  onLoggedIn: onLoggedIn,
                ),
                const SizedBox(height: 12),
                _EnvironmentPill(environment: environment),
                const SizedBox(height: 10),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 12,
                      color: AppColors.textFaint,
                    ),
                    SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '登录信息仅用于建立当前店铺安全会话',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 10,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: _QrLoginEntry(
            onPressed: () {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('扫码登录即将开放')));
            },
          ),
        ),
      ],
    );
  }
}

class _LoginVersionBadge extends StatelessWidget {
  const _LoginVersionBadge();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '版本号 ${AppVersion.value}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: Colors.white),
        ),
        child: Text(
          'v${AppVersion.value}',
          key: const Key('login-app-version-label'),
          style: const TextStyle(
            color: AppColors.textFaint,
            fontSize: 9,
            fontWeight: FontWeight.w600,
            height: 1.1,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

class _QrLoginEntry extends StatelessWidget {
  const _QrLoginEntry({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '扫码登录',
      child: Tooltip(
        message: '扫码登录',
        child: Material(
          key: const Key('global-login-qr-entry'),
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            child: const SizedBox(
              width: 48,
              height: 48,
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: EdgeInsets.only(top: 9, right: 9),
                  child: CustomPaint(
                    size: Size.square(27),
                    painter: _QrCornerPainter(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QrCornerPainter extends CustomPainter {
  const _QrCornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 7;
    final paint = Paint()..color = AppColors.purple600;

    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = unit;
    canvas.drawRect(
      Rect.fromLTWH(unit / 2, unit / 2, unit * 2, unit * 2),
      paint,
    );

    paint.style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(unit * 1.75, unit * 1.75, unit * 0.5, unit * 0.5),
      paint,
    );
    for (final module in const [
      Offset(4, 0),
      Offset(5, 0),
      Offset(4, 2),
      Offset(5, 3),
      Offset(0, 4),
      Offset(2, 4),
    ]) {
      canvas.drawRect(
        Rect.fromLTWH(
          module.dx * unit,
          module.dy * unit,
          unit * 0.82,
          unit * 0.82,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _QrCornerPainter oldDelegate) => false;
}

class _EnvironmentPill extends StatelessWidget {
  const _EnvironmentPill({required this.environment});

  final SellerEnvironment environment;

  @override
  Widget build(BuildContext context) {
    final test = environment.isTest;
    return Container(
      key: const Key('global-login-environment'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: test ? AppColors.amber50 : AppColors.green50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: test ? AppColors.amber200 : const Color(0xFFBBF7D0),
        ),
      ),
      child: Row(
        children: [
          Icon(
            test ? Icons.science_outlined : Icons.verified_outlined,
            size: 14,
            color: test ? AppColors.amber700 : AppColors.green600,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              test ? '测试环境 · 开发和联调专用' : '正式环境 · 商家账号登录',
              style: TextStyle(
                color: test ? AppColors.amber700 : AppColors.green600,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            environment.label,
            style: TextStyle(
              color: test ? AppColors.amber700 : AppColors.green600,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
