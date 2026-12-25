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
    builder: (context) => _ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel ?? AppLocalizations.of(context).actionCancel,
      icon: icon,
      destructive: destructive,
    ),
  );
  return confirmed ?? false;
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.icon,
    required this.destructive,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final IconData? icon;
  final bool destructive;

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
                color: destructive
                    ? scheme.errorContainer
                    : scheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              child: SizedBox.square(
                dimension: 56,
                child: Icon(
                  icon,
                  color: destructive ? scheme.error : scheme.primary,
                ),
              ),
            ),
          Text(title, style: theme.textTheme.titleLarge),
        ],
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: AppButton(
                  label: cancelLabel,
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
        ],
      ),
    );
  }
}
