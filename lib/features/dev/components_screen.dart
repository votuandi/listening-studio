import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text_field.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import '../../ui/dialogue_bubble.dart';
import '../../ui/empty_state.dart';

/// Trang `/dev/components`, chỉ có ở flavor dev: mọi widget dùng chung trong
/// `lib/ui/` ở một chỗ để so với mockup DS-01 đến DS-03. Thêm widget dùng
/// chung thì thêm mẫu vào đây.
class ComponentsScreen extends StatelessWidget {
  const ComponentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.devComponentsTitle)),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.xxl,
          children: [
            _Section(
              title: l10n.devButtonVariants,
              children: [
                for (final variant in AppButtonVariant.values)
                  AppButton(
                    label: _variantName(l10n, variant),
                    variant: variant,
                    icon: Icons.graphic_eq,
                    onPressed: () {},
                  ),
                AppButton(label: l10n.devButtonDisabled, onPressed: null),
              ],
            ),
            _Section(
              title: l10n.devButtonSizes,
              children: [
                for (final size in AppButtonSize.values)
                  AppButton(
                    label: _sizeName(l10n, size),
                    size: size,
                    onPressed: () {},
                  ),
              ],
            ),
            _Section(
              title: l10n.devTextFields,
              children: [
                AppTextField(
                  label: l10n.devFieldNormal,
                  hint: l10n.devFieldHint,
                  helper: l10n.devFieldHelper,
                ),
                AppTextField(
                  label: l10n.devFieldError,
                  error: l10n.devFieldErrorText,
                ),
                AppTextField(
                  label: l10n.devFieldDisabled,
                  helper: l10n.devFieldHelper,
                  enabled: false,
                ),
                AppTextField(
                  label: l10n.devFieldMultiline,
                  hint: l10n.devFieldHint,
                  maxLines: 3,
                ),
              ],
            ),
            _Section(
              title: l10n.devOverlays,
              children: [
                AppButton(
                  label: l10n.devOpenSheet,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showAppSheet<void>(
                    context,
                    title: l10n.devSampleTitle,
                    subtitle: l10n.devFieldHelper,
                    builder: (context) => Text(l10n.devSampleMessage),
                  ),
                ),
                AppButton(
                  label: l10n.devOpenConfirm,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showConfirmDialog(
                    context,
                    title: l10n.devSampleTitle,
                    message: l10n.devSampleMessage,
                    confirmLabel: l10n.devSampleConfirm,
                    icon: Icons.info_outline,
                  ),
                ),
                AppButton(
                  label: l10n.devOpenDestructive,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showConfirmDialog(
                    context,
                    title: l10n.devSampleTitle,
                    message: l10n.devSampleMessage,
                    confirmLabel: l10n.devSampleConfirm,
                    icon: Icons.delete_outline,
                    destructive: true,
                  ),
                ),
                AppButton(
                  label: l10n.devOpenChoice,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showChoiceDialog(
                    context,
                    title: l10n.devSampleTitle,
                    message: l10n.devSampleMessage,
                    primary: (label: l10n.devSampleConfirm, value: true),
                    secondary: (label: l10n.devSampleSecondary, value: false),
                    icon: Icons.info_outline,
                  ),
                ),
                AppButton(
                  label: l10n.devOpenToast,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showAppToast(context, l10n.devSampleToast),
                ),
                AppButton(
                  label: l10n.devOpenToastAction,
                  variant: AppButtonVariant.outline,
                  onPressed: () => showAppToast(
                    context,
                    l10n.devSampleToast,
                    action: (label: l10n.devSampleConfirm, onPressed: () {}),
                  ),
                ),
              ],
            ),
            _Section(
              title: l10n.devDialogue,
              children: [
                for (
                  var i = 0;
                  i < CharacterColors.of(context).colors.length;
                  i++
                )
                  DialogueBubble(
                    characterName: l10n.devSampleTitle,
                    colorIndex: i,
                    number: i + 1,
                    text: l10n.devSampleMessage,
                    duration: l10n.editorDuration('0:04'),
                    alignRight: i.isOdd,
                  ),
              ],
            ),
            _Section(
              title: l10n.devEmptyState,
              children: [
                EmptyState(
                  icon: Icons.headphones_outlined,
                  title: l10n.devSampleTitle,
                  message: l10n.devSampleMessage,
                  action: AppButton(
                    label: l10n.devSampleConfirm,
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _variantName(AppLocalizations l10n, AppButtonVariant variant) =>
      switch (variant) {
        AppButtonVariant.primary => l10n.devVariantPrimary,
        AppButtonVariant.secondary => l10n.devVariantSecondary,
        AppButtonVariant.success => l10n.devVariantSuccess,
        AppButtonVariant.danger => l10n.devVariantDanger,
        AppButtonVariant.dangerOutline => l10n.devVariantDangerOutline,
        AppButtonVariant.outline => l10n.devVariantOutline,
        AppButtonVariant.soft => l10n.devVariantSoft,
        AppButtonVariant.ghost => l10n.devVariantGhost,
      };

  String _sizeName(AppLocalizations l10n, AppButtonSize size) => switch (size) {
    AppButtonSize.large => l10n.devSizeLarge,
    AppButtonSize.regular => l10n.devSizeRegular,
    AppButtonSize.medium => l10n.devSizeMedium,
    AppButtonSize.small => l10n.devSizeSmall,
  };
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ...children,
      ],
    );
  }
}
