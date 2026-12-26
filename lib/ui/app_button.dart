import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';
import '../app/theme/app_theme_extensions.dart';

enum AppButtonVariant {
  /// Hành động chính, mỗi màn chỉ một nút.
  primary,

  /// Hành động phụ nổi bật (cam).
  secondary,
  success,
  danger,

  /// Như [danger] nhưng nhẹ hơn, khi màn không mời gọi bấm nút này.
  dangerOutline,
  outline,
  soft,

  /// Chỉ có chữ, không nổi khối.
  ghost,
}

enum AppButtonSize {
  large(AppSize.buttonLarge),
  regular(AppSize.button),
  medium(AppSize.buttonMedium),
  small(AppSize.buttonSmall);

  const AppButtonSize(this.height);

  final double height;
}

/// Nút nổi khối: có gờ đáy, khi nhấn thì lún xuống và mất gờ.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.icon,
    super.key,
  });

  final String label;

  /// `null` thì nút bị tắt.
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, textAlign: TextAlign.center);
    final icon = this.icon == null ? null : Icon(this.icon, size: 20);
    final sizeStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(AppSize.buttonMedium, size.height),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: size == AppButtonSize.small ? 14 : 22,
          vertical: AppSpacing.xxs,
        ),
      ),
      textStyle: size == AppButtonSize.small
          ? WidgetStatePropertyAll(Theme.of(context).textTheme.labelMedium)
          : null,
    );

    if (variant == AppButtonVariant.ghost) {
      return TextButton.icon(
        onPressed: onPressed,
        style: sizeStyle,
        icon: icon,
        label: text,
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: sizeStyle.merge(_raisedStyle(context)),
      // Mặc định cắt theo viền khi có backgroundBuilder, làm mất gờ nổi.
      clipBehavior: Clip.none,
      icon: icon,
      label: text,
    );
  }

  ButtonStyle _raisedStyle(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final elevation = AppElevation.of(context);
    final (background, foreground, shadows) = switch (variant) {
      AppButtonVariant.primary => (
        scheme.primary,
        scheme.onPrimary,
        elevation.buttonPrimary,
      ),
      AppButtonVariant.secondary => (
        scheme.secondary,
        scheme.onSecondary,
        elevation.buttonOrange,
      ),
      AppButtonVariant.success => (
        scheme.tertiary,
        scheme.onTertiary,
        elevation.buttonGreen,
      ),
      AppButtonVariant.danger => (
        scheme.error,
        scheme.onError,
        elevation.buttonDanger,
      ),
      AppButtonVariant.dangerOutline => (
        scheme.surface,
        scheme.error,
        elevation.buttonDangerOutline,
      ),
      AppButtonVariant.outline => (
        scheme.surface,
        scheme.primary,
        elevation.buttonOutline,
      ),
      AppButtonVariant.soft || AppButtonVariant.ghost => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        elevation.buttonOutline,
      ),
    };

    return ButtonStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? colors.onDisabled
            : foreground,
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(0),
      backgroundBuilder: (context, states, child) {
        final disabled = states.contains(WidgetState.disabled);
        final pressed = !disabled && states.contains(WidgetState.pressed);
        final Border? border;
        if (states.contains(WidgetState.focused)) {
          border = Border.all(color: scheme.onSurface, width: 2);
        } else if (variant == AppButtonVariant.outline && !disabled) {
          border = Border.all(color: scheme.outline, width: 2);
        } else if (variant == AppButtonVariant.dangerOutline && !disabled) {
          border = Border.all(color: scheme.errorContainer, width: 2);
        } else {
          border = null;
        }
        return Transform.translate(
          offset: Offset(0, pressed ? AppSize.buttonLedge : 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: disabled ? colors.disabled : background,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: border,
              boxShadow: switch ((disabled, pressed)) {
                (true, _) => elevation.buttonDisabled,
                (_, true) => null,
                _ => shadows,
              },
            ),
            child: child,
          ),
        );
      },
    );
  }
}
