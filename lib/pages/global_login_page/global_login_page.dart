import 'package:material_ui/material_ui.dart';

import '../../app_version.dart';
import '../../l10n/app_localizations.dart';
import '../../models/seller_account.dart';
import '../../services/merchant/seller_auth_service.dart';
import '../../services/platform/client_download_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/client_download_dialog.dart';
import '../../widgets/language_menu.dart';
import '../../widgets/seller_login_form.dart';

part 'widgets/login_widgets.dart';

class GlobalLoginPage extends StatefulWidget {
  const GlobalLoginPage({
    super.key,
    required this.authService,
    required this.clientDownloadService,
    required this.onLoggedIn,
    required this.language,
    required this.onLanguageChanged,
  });

  final SellerAuthService authService;
  final ClientDownloadService clientDownloadService;
  final ValueChanged<SellerSession> onLoggedIn;
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;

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
                                    language: widget.language,
                                    onLanguageChanged: widget.onLanguageChanged,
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
                                    language: widget.language,
                                    onLanguageChanged: widget.onLanguageChanged,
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
