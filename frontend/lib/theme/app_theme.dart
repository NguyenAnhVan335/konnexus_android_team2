import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

/// Cấu hình ThemeData cho chế độ sáng/tối theo màu nhấn đang chọn.
///
/// Material 3 đầy đủ: bo góc 14–16, AppBar phẳng, ô nhập filled bo tròn,
/// button cùng chiều cao 46, SnackBar nổi bo tròn, chuyển trang mượt.
class AppTheme {
  const AppTheme._();

  static ThemeData light(Color accent) => _build(accent, Brightness.light);

  static ThemeData dark(Color accent) => _build(accent, Brightness.dark);

  static ThemeData _build(Color accent, Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final Color surface = isDark ? AppColors.darkSurface : AppColors.white;
    final Color background =
        isDark ? AppColors.darkBackground : AppColors.background;
    final Color onSurface =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final Color secondaryText =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color outline = isDark ? AppColors.darkBorder : AppColors.border;
    final Color fill = isDark ? AppColors.darkSurface : AppColors.surfaceMuted;

    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      primary: accent,
      onPrimary: Colors.white,
      primaryContainer: isDark ? accent.withAlpha(60) : AppColors.primarySoft,
      onPrimaryContainer:
          isDark ? AppColors.primarySoft : AppColors.primaryDark,
      secondary: AppColors.primaryLight,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: fill,
      outline: outline,
      outlineVariant: outline,
      error: AppColors.danger,
    );

    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    final TextTheme textTheme = base.textTheme.apply(
      bodyColor: onSurface,
      displayColor: onSurface,
    );

    OutlineInputBorder inputBorder(Color color, {double width = 1}) {
      return OutlineInputBorder(
        borderRadius: AppSpacing.fieldRadius,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return base.copyWith(
      scaffoldBackgroundColor: background,
      canvasColor: background,
      textTheme: textTheme,
      primaryTextTheme: textTheme.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      iconTheme: IconThemeData(color: onSurface),
      appBarTheme: AppBarThemeData(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 4,
        actionsIconTheme: const IconThemeData(color: Colors.white, size: 22),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1,
        shadowColor: accent.withAlpha(30),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.cardRadius,
          side: BorderSide(color: outline),
        ),
      ),
      dividerTheme:
          DividerThemeData(color: outline, thickness: 0.8, space: 0.8),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fill,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(
          color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
          fontSize: 14,
        ),
        labelStyle: TextStyle(color: secondaryText, fontSize: 14),
        floatingLabelStyle: TextStyle(
          color: accent,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: secondaryText,
        suffixIconColor: secondaryText,
        errorStyle: const TextStyle(fontSize: 11.5, height: 1.3),
        border: inputBorder(outline),
        enabledBorder: inputBorder(outline),
        disabledBorder: inputBorder(outline.withAlpha(isDark ? 140 : 110)),
        focusedBorder: inputBorder(accent, width: 1.5),
        errorBorder: inputBorder(AppColors.danger),
        focusedErrorBorder: inputBorder(AppColors.danger, width: 1.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: outline,
          disabledForegroundColor:
              isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
          elevation: 0,
          minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: const RoundedRectangleBorder(
              borderRadius: AppSpacing.fieldRadius),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          side: BorderSide(color: outline),
          shape: const RoundedRectangleBorder(
              borderRadius: AppSpacing.fieldRadius),
          textStyle:
              const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(0, AppSpacing.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const RoundedRectangleBorder(
              borderRadius: AppSpacing.fieldRadius),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.textPrimary,
        contentTextStyle:
            const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
        actionTextColor:
            isDark ? AppColors.primarySoft : AppColors.primaryLight,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        elevation: 6,
        shape:
            const RoundedRectangleBorder(borderRadius: AppSpacing.fieldRadius),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: fill,
        circularTrackColor: fill,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: secondaryText,
        textColor: onSurface,
        dense: true,
        minVerticalPadding: 6,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        shape:
            const RoundedRectangleBorder(borderRadius: AppSpacing.fieldRadius),
        titleTextStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        subtitleTextStyle: TextStyle(fontSize: 12, color: secondaryText),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape:
            const RoundedRectangleBorder(borderRadius: AppSpacing.dialogRadius),
        titleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: onSurface,
        ),
        contentTextStyle:
            TextStyle(fontSize: 14, height: 1.45, color: secondaryText),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        modalBackgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: outline,
        shape:
            const RoundedRectangleBorder(borderRadius: AppSpacing.sheetRadius),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        indicatorColor: isDark ? accent.withAlpha(70) : AppColors.primarySoft,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (Set<WidgetState> states) {
            final bool selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? accent : secondaryText,
            );
          },
        ),
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) {
            final bool selected = states.contains(WidgetState.selected);
            return IconThemeData(
              size: 23,
              color: selected ? accent : secondaryText,
            );
          },
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      chipTheme: ChipThemeData(
        backgroundColor: fill,
        selectedColor: isDark ? accent.withAlpha(60) : AppColors.primarySoft,
        side: BorderSide(color: outline),
        shape:
            const RoundedRectangleBorder(borderRadius: AppSpacing.pillRadius),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.primarySoft : AppColors.primaryDark,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: accent,
        unselectedLabelColor: secondaryText,
        dividerColor: outline,
        indicatorSize: TabBarIndicatorSize.tab,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        indicator: BoxDecoration(
          color: isDark ? accent.withAlpha(60) : AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.textPrimary,
          borderRadius: BorderRadius.circular(AppSpacing.sm),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.danger,
        textColor: Colors.white,
      ),
    );
  }
}

/// Kiểu chữ dùng lại cho các khối nội dung (không phụ thuộc ThemeData).
class AppTextStyles {
  const AppTextStyles._();

  static const TextStyle screenTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(fontSize: 14, height: 1.4);

  static const TextStyle caption = TextStyle(fontSize: 12, height: 1.35);

  static const TextStyle label =
      TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

  static const TextStyle brand = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.2,
  );
}
