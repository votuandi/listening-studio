import 'package:material_ui/material_ui.dart';

import '../app/theme/app_dimensions.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_button.dart';

/// Hỏi xác nhận. Trả về `true` chỉ khi người dùng bấm nút [confirmLabel];
/// bấm Huỷ, chạm ra ngoài hay nút Back đều là `false`.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  IconData? icon,
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AppDialog(
        title: title,
        message: message,
        icon: icon,
        iconBackground: destructive
            ? scheme.errorContainer
            : scheme.primaryContainer,
        iconColor: destructive ? scheme.error : scheme.primary,
        actions: Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: AppButton(
                label: cancelLabel ?? AppLocalizations.of(context).actionCancel,
                variant: AppButtonVariant.outline,
                size: AppButtonSize.medium,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            Expanded(
              child: AppButton(
                label: confirmLabel,
                variant: destructive
                    ? AppButtonVariant.danger
                    : AppButtonVariant.primary,
                size: AppButtonSize.medium,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      );
    },
  );
  return confirmed ?? false;
}

/// Hỏi chọn cách làm, nút xếp dọc; có [cancelLabel] thì thêm nút huỷ. Trả về giá trị của nút được bấm, hoặc `null` khi huỷ hay đóng hộp thoại.
Future<T?> showChoiceDialog<T extends Object>(
  BuildContext context, {
  required String title,
  required String message,
  required ({String label, T value}) primary,
  ({String label, T value})? secondary,
  String? cancelLabel,
  IconData? icon,
  bool warning = true,
}) {
  return showDialog<T>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AppDialog(
        title: title,
        message: message,
        icon: icon,
        iconBackground: warning
            ? scheme.secondaryContainer
            : scheme.primaryContainer,
        iconColor: warning ? scheme.onSecondaryContainer : scheme.primary,
        actions: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            AppButton(
              label: primary.label,
              size: AppButtonSize.medium,
              onPressed: () => Navigator.of(context).pop(primary.value),
            ),
            if (secondary != null)
              AppButton(
                label: secondary.label,
                variant: AppButtonVariant.outline,
                size: AppButtonSize.medium,
                onPressed: () => Navigator.of(context).pop(secondary.value),
              ),
            if (cancelLabel != null)
              AppButton(
                label: cancelLabel,
                variant: AppButtonVariant.ghost,
                size: AppButtonSize.medium,
                onPressed: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      );
    },
  );
}

/// Báo một việc cần giáo viên đọc kỹ hơn thông báo ngắn, chỉ có nút Đóng.
Future<void> showMessageDialog(
  BuildContext context, {
  required String title,
  required String message,
  IconData? icon,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return AppDialog(
        title: title,
        message: message,
        icon: icon,
        iconBackground: scheme.secondaryContainer,
        iconColor: scheme.onSecondaryContainer,
        actions: AppButton(
          label: AppLocalizations.of(context).actionClose,
          size: AppButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(),
        ),
      );
    },
  );
}

/// Khung chung của mọi hộp thoại: biểu tượng, tiêu đề, lời nhắn, nội dung
/// riêng và các nút.
class AppDialog extends StatelessWidget {
  const AppDialog({
    required this.title,
    required this.actions,
    this.message,
    this.icon,
    this.iconBackground,
    this.iconColor,
    this.body,
    super.key,
  });

  final String title;
  final String? message;
  final IconData? icon;
  final Color? iconBackground;
  final Color? iconColor;

  /// Ô nhập hoặc danh sách lựa chọn, nằm giữa [message] và [actions].
  final Widget? body;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AlertDialog(
      scrollable: true,
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
      contentPadding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          if (icon != null)
            DecoratedBox(
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              child: SizedBox.square(
                dimension: 56,
                child: Icon(icon, color: iconColor),
              ),
            ),
          Text(title, style: theme.textTheme.titleLarge),
        ],
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message case final message?)
            Text(
              message,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          if (body case final body?) ...[
            const SizedBox(height: AppSpacing.sm),
            body,
          ],
          const SizedBox(height: AppSpacing.md),
          actions,
        ],
      ),
    );
  }
}
