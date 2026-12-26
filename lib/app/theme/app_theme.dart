import 'package:material_ui/material_ui.dart';

import 'app_dimensions.dart';
import 'app_palette.dart';
import 'app_theme_extensions.dart';

/// Theme sáng và tối dựng từ `design/tokens.json`. Màn hình chỉ đọc theme,
/// không tự khai màu hay cỡ chữ.
abstract final class AppTheme {
  static const headingFont = 'Baloo 2';
  static const bodyFont = 'Be Vietnam Pro';

  static final ThemeData light = _build(
    brightness: Brightness.light,
    palette: AppPalette.light,
    characters: CharacterColors.light,
    backgrounds: AppBackgrounds.light,
    softShadow: const Color(0xFF4C2FA0),
  );

  static final ThemeData dark = _build(
    brightness: Brightness.dark,
    palette: AppPalette.dark,
    characters: CharacterColors.dark,
    backgrounds: AppBackgrounds.dark,
    softShadow: const Color(0xFF000000),
  );

  static ColorScheme _scheme(Brightness brightness, AppPalette p) =>
      ColorScheme(
        brightness: brightness,
        primary: p.primary,
        onPrimary: p.onPrimary,
        primaryContainer: p.primarySoft,
        onPrimaryContainer: p.primary,
        secondary: p.orange,
        onSecondary: p.onOrange,
        secondaryContainer: p.orangeSoft,
        onSecondaryContainer: p.orangeText,
        tertiary: p.green,
        onTertiary: p.onGreen,
        tertiaryContainer: p.greenSoft,
        onTertiaryContainer: p.greenText,
        error: p.danger,
        onError: p.onDanger,
        errorContainer: p.dangerSoft,
        onErrorContainer: p.dangerText,
        surface: p.surface,
        onSurface: p.ink,
        onSurfaceVariant: p.muted,
        surfaceContainerLowest: p.surface,
        surfaceContainerLow: p.surfaceSubtle,
        surfaceContainer: p.surfaceSubtle,
        surfaceContainerHigh: p.track,
        surfaceContainerHighest: p.track,
        outline: p.primaryBorder,
        outlineVariant: p.line,
        inverseSurface: p.ink,
        onInverseSurface: p.surface,
        inversePrimary: p.primaryBorder,
        shadow: const Color(0xFF000000),
        scrim: p.scrim,
        surfaceTint: Colors.transparent,
      );

  static const _textTheme = TextTheme(
    // Con số lớn trong vòng tiến độ, mockup R01
    displayMedium: TextStyle(
      fontFamily: headingFont,
      fontSize: 52,
      height: 1,
      fontWeight: FontWeight.w800,
      letterSpacing: 0,
    ),
    // display
    displaySmall: TextStyle(
      fontFamily: headingFont,
      fontSize: 32,
      height: 35 / 32,
      fontWeight: FontWeight.w800,
      letterSpacing: 0,
    ),
    // h1
    headlineSmall: TextStyle(
      fontFamily: headingFont,
      fontSize: 24,
      height: 28 / 24,
      fontWeight: FontWeight.w800,
      letterSpacing: 0,
    ),
    // h2
    titleLarge: TextStyle(
      fontFamily: headingFont,
      fontSize: 20,
      height: 24 / 20,
      fontWeight: FontWeight.w800,
      letterSpacing: 0,
    ),
    // bodyStrong
    titleMedium: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    // body
    bodyLarge: TextStyle(
      fontSize: 15,
      height: 23 / 15,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
    ),
    bodyMedium: TextStyle(
      fontSize: 15,
      height: 23 / 15,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
    ),
    // caption
    bodySmall: TextStyle(
      fontSize: 13,
      height: 19 / 13,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
    ),
    // button
    labelLarge: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    // Nhãn ô nhập và nhãn tab
    labelMedium: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    ),
    // overline
    labelSmall: TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.72,
    ),
  );

  static ThemeData _build({
    required Brightness brightness,
    required AppPalette palette,
    required CharacterColors characters,
    required AppBackgrounds backgrounds,
    required Color softShadow,
  }) {
    final scheme = _scheme(brightness, palette);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
    );
    const buttonSize = Size(AppSize.buttonMedium, AppSize.button);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 22);

    OutlineInputBorder inputBorder(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.button),
      borderSide: BorderSide(color: color, width: 2),
    );

    return ThemeData(
      colorScheme: scheme,
      fontFamily: bodyFont,
      textTheme: _textTheme,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [
        AppColors.fromPalette(palette),
        characters,
        backgrounds,
        AppElevation.fromPalette(palette, softShadow: softShadow),
      ],
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          minimumSize: buttonSize,
          padding: buttonPadding,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          minimumSize: buttonSize,
          padding: buttonPadding,
          side: BorderSide(color: scheme.outline, width: 2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          minimumSize: buttonSize,
          padding: buttonPadding,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(AppSize.iconButton),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? palette.disabledBg
              : palette.surface,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        constraints: const BoxConstraints(minHeight: AppSize.input),
        hintStyle: TextStyle(color: palette.muted),
        helperStyle: TextStyle(color: palette.muted),
        errorStyle: TextStyle(color: palette.dangerText),
        errorMaxLines: 3,
        helperMaxLines: 3,
        border: inputBorder(palette.line),
        enabledBorder: inputBorder(palette.line),
        disabledBorder: inputBorder(palette.disabledBg),
        focusedBorder: inputBorder(palette.primary),
        errorBorder: inputBorder(palette.danger),
        focusedErrorBorder: inputBorder(palette.danger),
      ),
      searchBarTheme: SearchBarThemeData(
        constraints: const BoxConstraints(minHeight: AppSize.input),
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(palette.surface),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.focused)
                ? palette.primary
                : palette.line,
            width: 2,
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xxs),
        ),
        textStyle: WidgetStatePropertyAll(
          _textTheme.bodyLarge!.copyWith(color: palette.ink),
        ),
        hintStyle: WidgetStatePropertyAll(
          _textTheme.bodyLarge!.copyWith(color: palette.muted),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.orange,
        foregroundColor: palette.onOrange,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        sizeConstraints: const BoxConstraints.tightFor(
          width: AppSize.fab,
          height: AppSize.fab,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.fab),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: AppSize.navBar,
        backgroundColor: Colors.transparent,
        elevation: 0,
        indicatorColor: palette.primarySoft,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? palette.primary
                : palette.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => _textTheme.labelMedium!.copyWith(
            fontFamily: bodyFont,
            color: states.contains(WidgetState.selected)
                ? palette.primary
                : palette.muted,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w600,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        modalBarrierColor: palette.scrim,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheetTop),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        barrierColor: palette.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 10,
        inactiveTrackColor: scheme.surfaceContainerHigh,
        thumbShape: _RingThumbShape(scheme.surfaceContainerLowest),
        // Bước nhỏ: chấm của từng nấc chỉ làm rối thanh trượt.
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
        // Chiều cao đủ 48 dp để chạm.
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: (48 - 2 * _RingThumbShape.radius) / 2,
        ),
      ),
      dividerTheme: DividerThemeData(color: palette.line, space: 1),
    );
  }
}

/// Núm thanh trượt nền trắng, viền theo màu của thanh, mockup B04.
class _RingThumbShape extends SliderComponentShape {
  const _RingThumbShape(this.fill);

  final Color fill;

  static const radius = 14.0;
  static const _ring = 3.0;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) => context.canvas
    ..drawCircle(center, radius, Paint()..color = sliderTheme.thumbColor!)
    ..drawCircle(center, radius - _ring, Paint()..color = fill);
}
