import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/import/import_file.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';

/// Báo lỗi import: file có mật khẩu thì mở hộp thoại kèm cách sửa, còn lại là
/// thông báo ngắn. [context] phải nằm dưới Navigator.
void showImportFailure(BuildContext context, ImportException error) {
  final l10n = AppLocalizations.of(context);
  final message = switch (error.failure) {
    ImportFailure.passwordProtected => null,
    ImportFailure.tooLarge => l10n.importTooLarge(error.maxMegabytes!),
    ImportFailure.tooLong => l10n.importTooLong(
      error.wordCount!,
      maxPassageWords,
    ),
    ImportFailure.empty => l10n.importEmpty,
    ImportFailure.unreadable => l10n.importUnreadable,
  };
  if (message != null) {
    showAppToast(context, message);
    return;
  }
  unawaited(
    showMessageDialog(
      context,
      title: l10n.importUnreadable,
      message: l10n.importPasswordProtected,
      icon: Icons.lock_outline_rounded,
    ),
  );
}
