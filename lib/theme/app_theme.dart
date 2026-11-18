import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const background = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const border = Color(0xFFE5E7EB);
  static const softBorder = Color(0xFFF3F4F6);
  static const subtleBorder = Color(0xFFE2E8F0);
  static const text = Color(0xFF1F2937);
  static const textStrong = Color(0xFF111827);
  static const textSecondary = Color(0xFF4B5563);
  static const textMuted = Color(0xFF6B7280);
  static const textFaint = Color(0xFF9CA3AF);
  static const gray50 = Color(0xFFF9FAFB);
  static const gray100 = Color(0xFFF3F4F6);
  static const gray200 = Color(0xFFE5E7EB);
  static const gray300 = Color(0xFFD1D5DB);
  static const gray500 = Color(0xFF6B7280);
  static const gray600 = Color(0xFF4B5563);
  static const gray700 = Color(0xFF374151);
  static const gray800 = Color(0xFF1F2937);
  static const purple = Color(0xFF8B5CF6);
  static const purple600 = Color(0xFF9333EA);
  static const purple700 = Color(0xFF7E22CE);
  static const purple100 = Color(0xFFF3E8FF);
  static const purple50 = Color(0xFFFAF5FF);
  static const green = Color(0xFF22C55E);
  static const green600 = Color(0xFF16A34A);
  static const green50 = Color(0xFFF0FDF4);
  static const amber = Color(0xFFF59E0B);
  static const amber50 = Color(0xFFFFFBEB);
  static const amber200 = Color(0xFFFDE68A);
  static const amber700 = Color(0xFFB45309);
  static const red = Color(0xFFEF4444);
  static const blue = Color(0xFF2563EB);
  static const blue50 = Color(0xFFEFF6FF);
}

abstract final class AppTheme {
  static const fontFallback = <String>[
    'Inter',
    'PingFang SC',
    'Microsoft YaHei',
    'Noto Sans CJK SC',
    'sans-serif',
  ];

  static WidgetStateProperty<MouseCursor> get _clickCursor {
    return WidgetStateProperty.resolveWith((states) {
      return states.contains(WidgetState.disabled)
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click;
    });
  }

  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: AppColors.purple,
      secondary: AppColors.purple600,
      surface: AppColors.card,
      error: AppColors.red,
      onPrimary: Colors.white,
      onSurface: AppColors.text,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamilyFallback: fontFallback,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
      fontFamilyFallback: fontFallback,
    );

    return base.copyWith(
      textTheme: textTheme.copyWith(
        bodyLarge: textTheme.bodyLarge?.copyWith(fontSize: 14, height: 1.45),
        bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 13, height: 1.45),
        bodySmall: textTheme.bodySmall?.copyWith(fontSize: 12, height: 1.4),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        hintStyle: const TextStyle(
          color: AppColors.textFaint,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        suffixStyle: const TextStyle(color: AppColors.textFaint, fontSize: 11),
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.red),
        ),
      ),
      dividerColor: AppColors.border,
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(mouseCursor: _clickCursor),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(mouseCursor: _clickCursor),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(mouseCursor: _clickCursor),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(mouseCursor: _clickCursor),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(mouseCursor: _clickCursor),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.gray800,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 11),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(const Color(0xFFCBD5E1)),
        radius: const Radius.circular(20),
        thickness: WidgetStateProperty.all(6),
      ),
    );
  }
}
