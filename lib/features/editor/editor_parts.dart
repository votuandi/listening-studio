import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../domain/passage.dart';
import '../../domain/project_summary.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_pill.dart';
import '../../ui/confirm_dialog.dart';
import '../library/library_labels.dart';
import 'autosave.dart';

/// Phần dùng chung của màn soạn đoạn văn và hội thoại.

String autosaveLabel(AppLocalizations l10n, AutosaveStatus status) =>
    switch (status) {
      AutosaveStatus.saved => l10n.editorSaved,
      AutosaveStatus.pending => l10n.editorSaving,
      AutosaveStatus.failed => l10n.editorNotSaved,
    };

/// Lưu bằng [flush] trước khi rời màn; không lưu được thì hỏi. Trả về true khi
/// được rời đi.
Future<bool> saveBeforeLeaving(
  BuildContext context,
  Future<bool> Function() flush,
) async {
  while (!await flush()) {
    if (!context.mounted) return false;
    final l10n = AppLocalizations.of(context);
    final retry = await showChoiceDialog(
      context,
      icon: Icons.warning_amber_outlined,
      title: l10n.editorNotSaved,
      message: l10n.editorLeaveMessage,
      primary: (label: l10n.actionRetry, value: true),
      secondary: (label: l10n.editorLeave, value: false),
    );
    if (retry == null) return false;
    if (!retry) break;
  }
  return context.mounted;
}

String tooLongMessage(AppLocalizations l10n, int wordCount) =>
    l10n.editorTooLong(maxPassageWords, wordCount - maxPassageWords);

/// Nút "Tạo âm thanh". Bài trống hoặc quá dài thì tắt, chạm vào sẽ giải thích.
/// Bài có tag sai thì nút đưa tới chỗ sai.
class CreateAudioButton extends StatelessWidget {
  const CreateAudioButton({
    required this.isEmpty,
    required this.wordCount,
    required this.onCreate,
    required this.tagProblems,
    required this.onShowTagProblem,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    super.key,
  });

  final bool isEmpty;
  final int wordCount;
  final VoidCallback onCreate;

  /// Số tag sai cú pháp trong bài.
  final int tagProblems;
  final VoidCallback onShowTagProblem;
  final AppButtonVariant variant;
  final AppButtonSize size;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!isEmpty && tagProblems > 0) {
      return AppButton(
        label: l10n.editorTagProblems(tagProblems),
        icon: Icons.error_outline,
        variant: AppButtonVariant.dangerOutline,
        size: size,
        onPressed: onShowTagProblem,
      );
    }
    final blocked = isEmpty
        ? l10n.editorCreateEmpty
        : wordCount > maxPassageWords
        ? tooLongMessage(l10n, wordCount)
        : null;
    final button = AppButton(
      label: l10n.editorCreateAudio,
      icon: Icons.graphic_eq,
      variant: variant,
      size: size,
      onPressed: blocked == null ? onCreate : null,
    );
    if (blocked == null) return button;
    return Tooltip(
      message: blocked,
      triggerMode: TooltipTriggerMode.tap,
      child: button,
    );
  }
}

/// Thanh thông tin: [countLabel] (số câu hoặc số lượt), số từ và thời lượng
/// ước tính.
class EditorStats extends StatelessWidget {
  const EditorStats({
    required this.countLabel,
    required this.wordCount,
    required this.duration,
    required this.audioStatus,
    super.key,
  });

  final String countLabel;
  final int wordCount;
  final Duration duration;

  /// Lượt phải đọc lại đã có dấu riêng, nên ở đây chỉ báo khi chỉ cần ghép lại.
  final AudioStatus audioStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    final isTooLong = wordCount > maxPassageWords;
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xxs,
      children: [
        AppPill(
          label: countLabel,
          background: scheme.primaryContainer,
          foreground: scheme.onPrimaryContainer,
        ),
        AppPill(
          label: l10n.editorWordCount(wordCount),
          background: isTooLong
              ? scheme.errorContainer
              : scheme.primaryContainer,
          foreground: isTooLong
              ? scheme.onErrorContainer
              : scheme.onPrimaryContainer,
        ),
        AppPill(
          label: l10n.editorDuration(minutesSeconds(duration)),
          background: colors.audioReady,
          foreground: colors.onAudioReady,
        ),
        if (audioStatus == AudioStatus.needsMix)
          AppPill(
            label: l10n.audioStatusNeedsMix,
            background: colors.audioStale,
            foreground: colors.onAudioStale,
          ),
      ],
    );
  }
}
