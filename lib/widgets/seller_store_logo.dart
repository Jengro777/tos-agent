import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class SellerStoreLogo extends StatelessWidget {
  const SellerStoreLogo({
    super.key,
    required this.imageUrl,
    this.size = 34,
    this.fallbackIcon = Icons.storefront_rounded,
    this.backgroundColor = AppColors.purple50,
    this.foregroundColor = AppColors.purple600,
  });

  final String? imageUrl;
  final double size;
  final IconData fallbackIcon;
  final Color backgroundColor;
  final Color foregroundColor;

  // Keep remote logos disabled until the uploaded assets are verified.
  static const bool enableRemoteLogos = false;

  @override
  Widget build(BuildContext context) {
    final normalizedUrl = enableRemoteLogos ? _normalizeUrl(imageUrl) : null;
    if (normalizedUrl == null) return _fallback();

    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _fallback(),
            Image.network(
              normalizedUrl,
              key: const Key('store-logo-image'),
              fit: BoxFit.cover,
              semanticLabel: context.tr('ui.store_logo', '店铺 Logo'),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
              loadingBuilder: (context, child, progress) {
                return progress == null ? child : const SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      key: const Key('store-logo-fallback'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(fallbackIcon, size: size * 0.5, color: foregroundColor),
    );
  }

  static String? _normalizeUrl(String? value) {
    final url = value?.trim() ?? '';
    if (url.isEmpty) return null;
    if (url.startsWith('//')) return 'https:$url';
    return url;
  }
}
