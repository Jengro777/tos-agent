import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

BoxDecoration cardDecoration({
  double radius = 12,
  Color color = AppColors.card,
  Color borderColor = AppColors.softBorder,
  bool selected = false,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: selected ? AppColors.purple : borderColor,
      width: selected ? 1.4 : 1,
    ),
    boxShadow: selected
        ? [
            BoxShadow(
              color: AppColors.purple.withValues(alpha: 0.13),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = const EdgeInsets.only(bottom: 16),
    this.borderColor = AppColors.softBorder,
    this.radius = 12,
    this.color = AppColors.card,
    this.selected = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color borderColor;
  final double radius;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: cardDecoration(
        radius: radius,
        color: color,
        borderColor: borderColor,
        selected: selected,
      ),
      child: child,
    );
    if (onTap == null) return card;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class TinyCard extends StatelessWidget {
  const TinyCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.only(bottom: 12),
    this.selected = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry margin;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      margin: margin,
      selected: selected,
      onTap: onTap,
      child: child,
    );
  }
}

class AiEditTargetButton extends StatelessWidget {
  const AiEditTargetButton({
    super.key,
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple50 : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFFC4B5FD) : AppColors.gray200,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.auto_awesome_rounded,
              size: 12,
              color: selected ? AppColors.purple600 : AppColors.textFaint,
            ),
            const SizedBox(width: 4),
            Text(
              selected
                  ? context.tr('ai.editing', 'AI 编辑中')
                  : context.tr('ai.edit', 'AI 编辑'),
              style: TextStyle(
                color: selected ? AppColors.purple700 : AppColors.textMuted,
                fontSize: 9,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    super.key,
    this.icon,
    this.trailing,
    this.small = false,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  final String title;
  final IconData? icon;
  final Widget? trailing;
  final bool small;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final content = Row(
      children: [
        if (icon != null) ...[
          Icon(
            icon,
            size: small ? 14 : 16,
            color: small ? AppColors.textMuted : AppColors.purple,
          ),
          SizedBox(width: small ? 6 : 8),
        ],
        Expanded(
          child: Text(
            context.localizeFallback(title),
            style: TextStyle(
              fontSize: small ? 13 : 14,
              fontWeight: small ? FontWeight.w500 : FontWeight.w600,
              color: small ? AppColors.gray700 : AppColors.text,
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
    return Padding(padding: margin, child: content);
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(
    this.text, {
    super.key,
    this.required = false,
    this.small = false,
    this.trailing,
  });

  final String text;
  final bool required;
  final bool small;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: small ? 3 : 5),
      child: Row(
        children: [
          Flexible(
            child: Text.rich(
              TextSpan(
                text: context.localizeFallback(text),
                children: [
                  if (required)
                    TextSpan(
                      text: ' ${context.tr('ui.required', '必填')}',
                      style: const TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              style: TextStyle(
                fontSize: small ? 11 : 12,
                height: 1.3,
                fontWeight: FontWeight.w500,
                color: small ? AppColors.textSecondary : AppColors.gray600,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class HelpText extends StatelessWidget {
  const HelpText(this.text, {super.key, this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        context.localizeFallback(text),
        style: TextStyle(
          color: AppColors.textFaint,
          fontSize: small ? 10 : 11,
          height: 1.4,
        ),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.hint,
    this.small = false,
    this.readOnly = false,
    this.obscureText = false,
    this.maxLines = 1,
    this.minLines,
    this.height,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.suffixText,
    this.enabled = true,
    this.textInputAction,
    this.autofocus = false,
  });

  final TextEditingController? controller;
  final String? hint;
  final bool small;
  final bool readOnly;
  final bool obscureText;
  final int? maxLines;
  final int? minLines;
  final double? height;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? suffixText;
  final bool enabled;
  final TextInputAction? textInputAction;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      readOnly: readOnly,
      obscureText: obscureText,
      maxLines: maxLines,
      minLines: minLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      enabled: enabled,
      textInputAction: textInputAction,
      autofocus: autofocus,
      cursorColor: AppColors.purple,
      style: TextStyle(
        fontSize: small ? 13 : 14,
        height: 1.45,
        color: readOnly ? AppColors.textFaint : AppColors.textStrong,
      ),
      decoration: InputDecoration(
        hintText: hint == null ? null : context.localizeFallback(hint!),
        hintStyle: TextStyle(
          fontSize: small ? 12 : 14,
          color: AppColors.textFaint,
          fontWeight: FontWeight.w400,
        ),
        suffixText: suffixText,
        contentPadding: EdgeInsets.symmetric(
          horizontal: small ? 10 : 12,
          vertical: small ? 7 : 8,
        ),
        filled: readOnly,
        fillColor: readOnly ? AppColors.gray50 : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(small ? 6 : 8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(small ? 6 : 8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(small ? 6 : 8),
          borderSide: const BorderSide(color: AppColors.purple),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(small ? 6 : 8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );

    if (height == null) return field;
    return SizedBox(height: height, child: field);
  }
}

class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.small = false,
    this.enabled = true,
    this.hint,
    this.selectedItemBuilder,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final bool small;
  final bool enabled;
  final String? hint;
  final List<Widget> Function(BuildContext context)? selectedItemBuilder;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: small ? 32 : 38),
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 12),
      decoration: BoxDecoration(
        color: enabled ? Colors.white : AppColors.gray50,
        borderRadius: BorderRadius.circular(small ? 6 : 8),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: hint == null
              ? null
              : Text(
                  context.localizeFallback(hint!),
                  style: TextStyle(
                    color: AppColors.textFaint,
                    fontSize: small ? 12 : 14,
                  ),
                ),
          isDense: true,
          isExpanded: true,
          borderRadius: BorderRadius.circular(8),
          padding: EdgeInsets.zero,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: AppColors.textFaint,
          ),
          style: TextStyle(
            color: AppColors.textStrong,
            fontSize: small ? 13 : 14,
            fontWeight: FontWeight.w400,
            fontFamilyFallback: AppTheme.fontFallback,
          ),
          selectedItemBuilder: selectedItemBuilder,
          items: items,
          onChanged: enabled ? onChanged : null,
        ),
      ),
    );
  }
}

enum AppButtonVariant { primary, secondary, outline, soft, ghost, dangerSoft }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = AppButtonVariant.secondary,
    this.small = false,
    this.expand = false,
    this.trailing,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool small;
  final bool expand;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final background = switch (variant) {
      AppButtonVariant.primary => AppColors.purple600,
      AppButtonVariant.secondary => Colors.white,
      AppButtonVariant.outline => AppColors.purple50,
      AppButtonVariant.soft => AppColors.gray100,
      AppButtonVariant.ghost => Colors.transparent,
      AppButtonVariant.dangerSoft => const Color(0xFFFEE2E2),
    };
    final foreground = switch (variant) {
      AppButtonVariant.primary => Colors.white,
      AppButtonVariant.outline => AppColors.purple600,
      AppButtonVariant.soft => AppColors.textSecondary,
      AppButtonVariant.ghost => AppColors.textSecondary,
      AppButtonVariant.dangerSoft => const Color(0xFF991B1B),
      _ => AppColors.textSecondary,
    };
    final border = switch (variant) {
      AppButtonVariant.secondary => const BorderSide(color: AppColors.gray300),
      AppButtonVariant.outline => const BorderSide(color: Color(0xFFC4B5FD)),
      _ => BorderSide.none,
    };
    final button = TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: Size(0, small ? 30 : 36),
        padding: EdgeInsets.symmetric(
          horizontal: small ? 11 : 16,
          vertical: small ? 5 : 8,
        ),
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: AppColors.gray300,
        disabledForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(small ? 6 : 8),
          side: border,
        ),
        textStyle: TextStyle(
          fontSize: small ? 12 : 14,
          height: 1.2,
          fontWeight: FontWeight.w500,
          fontFamilyFallback: AppTheme.fontFallback,
        ),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: small ? 12 : 14),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              context.localizeFallback(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class ResponsiveFieldGrid extends StatelessWidget {
  const ResponsiveFieldGrid({
    super.key,
    required this.children,
    this.breakpoint = 520,
    this.spacing = 16,
    this.runSpacing = 14,
    this.minTwoColumnWidth,
  });

  final List<Widget> children;
  final double breakpoint;
  final double spacing;
  final double runSpacing;
  final double? minTwoColumnWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useTwoColumns =
            constraints.maxWidth >= (minTwoColumnWidth ?? breakpoint);
        if (!useTwoColumns) {
          return Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: runSpacing),
                children[i],
              ],
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += 2) {
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: children[i]),
                SizedBox(width: spacing),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) SizedBox(height: runSpacing),
              rows[i],
            ],
          ],
        );
      },
    );
  }
}

class AppDivider extends StatelessWidget {
  const AppDivider({
    super.key,
    this.height = 1,
    this.margin = EdgeInsets.zero,
    this.color = AppColors.gray200,
  });

  final double height;
  final EdgeInsetsGeometry margin;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(height: height, margin: margin, color: color);
  }
}

class DashedBorderBox extends StatelessWidget {
  const DashedBorderBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.radius = 12,
    this.color = AppColors.subtleBorder,
    this.background = Colors.transparent,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final Color background;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(
        color: color,
        radius: radius,
        strokeWidth: 1.4,
      ),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          hoverColor: AppColors.purple50.withValues(alpha: 0.8),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 5), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return color != oldDelegate.color ||
        radius != oldDelegate.radius ||
        strokeWidth != oldDelegate.strokeWidth;
  }
}

class PillLabel extends StatelessWidget {
  const PillLabel({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.fontSize = 9,
  });

  final String label;
  final Color background;
  final Color foreground;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        context.localizeFallback(label),
        style: TextStyle(
          color: foreground,
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          height: 1.25,
        ),
      ),
    );
  }
}

class InlineHint extends StatelessWidget {
  const InlineHint({
    super.key,
    required this.children,
    this.background = AppColors.gray50,
    this.border = AppColors.gray100,
    this.padding = const EdgeInsets.all(8),
  });

  final List<Widget> children;
  final Color background;
  final Color border;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            children[i],
          ],
        ],
      ),
    );
  }
}

class InfoLine extends StatelessWidget {
  const InfoLine(
    this.text, {
    super.key,
    this.icon,
    this.color = AppColors.textFaint,
    this.fontSize = 10,
  });

  final String text;
  final IconData? icon;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: fontSize + 1, color: color),
          ),
          const SizedBox(width: 3),
        ],
        Flexible(
          child: Text(
            context.localizeFallback(text),
            style: TextStyle(color: color, fontSize: fontSize, height: 1.35),
          ),
        ),
      ],
    );
  }
}
