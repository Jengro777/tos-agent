import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

class LanguageMenuButton extends StatelessWidget {
  const LanguageMenuButton({
    super.key,
    required this.language,
    required this.onChanged,
    this.compact = false,
  });

  final AppLanguage language;
  final ValueChanged<AppLanguage> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<AppLanguage>(
      key: const Key('language-menu'),
      tooltip: context.tr('common.interface_language', '界面语言'),
      initialValue: language,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final option in AppLanguage.values)
          PopupMenuItem(
            value: option,
            child: Row(
              children: [
                Icon(
                  option == language
                      ? Icons.check_rounded
                      : Icons.translate_rounded,
                  size: 17,
                  color: option == language
                      ? AppColors.purple600
                      : AppColors.textMuted,
                ),
                const SizedBox(width: 9),
                Text(
                  option.label,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.gray200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.translate_rounded,
              size: 15,
              color: AppColors.textMuted,
            ),
            if (!compact) ...[
              const SizedBox(width: 5),
              Text(
                language.label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
