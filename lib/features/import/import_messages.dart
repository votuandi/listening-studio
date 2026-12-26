import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/import/import_file.dart';
import '../../core/import/sheet_builder.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import 'convert_guide_sheet.dart';

/// Báo lỗi import: file cần giáo viên tự xử lý (có mật khẩu, định dạng cũ) thì
/// mở hộp thoại kèm cách sửa, còn lại là thông báo ngắn. [context] phải nằm
/// dưới Navigator.
void showImportFailure(BuildContext context, ImportException error) {
  final l10n = AppLocalizations.of(context);
  void toast(String message) => showAppToast(context, message);
  switch (error.failure) {
    case ImportFailure.tooLarge:
      toast(l10n.importTooLarge(error.maxMegabytes!));
    case ImportFailure.tooLong:
      toast(l10n.importTooLong(error.wordCount!, maxPassageWords));
    case ImportFailure.tooManyRows:
      toast(l10n.importTooManyRows(maxSheetRows));
    case ImportFailure.empty:
      toast(l10n.importEmpty);
    case ImportFailure.unreadable:
      toast(l10n.importUnreadable);
    case ImportFailure.passwordProtected:
      unawaited(
        showMessageDialog(
          context,
          title: l10n.importUnreadable,
          message: l10n.importPasswordProtected,
          icon: Icons.lock_outline_rounded,
        ),
      );
    case ImportFailure.unsupportedDoc:
      unawaited(_showOldFormat(context, OldFormat.doc));
    case ImportFailure.unsupportedXls:
      unawaited(_showOldFormat(context, OldFormat.xls));
  }
}

Future<void> _showOldFormat(BuildContext context, OldFormat format) async {
  final l10n = AppLocalizations.of(context);
  final (title, message) = switch (format) {
    OldFormat.doc => (l10n.importDocTitle, l10n.importDocMessage),
    OldFormat.xls => (l10n.importXlsTitle, l10n.importXlsMessage),
  };
  final openGuide = await showChoiceDialog(
    context,
    title: title,
    message: message,
    icon: Icons.warning_amber_rounded,
    primary: (label: l10n.importGuideOpen, value: true),
    cancelLabel: l10n.actionClose,
  );
  if (openGuide == null || !context.mounted) return;
  await showConvertGuide(context, format);
}
