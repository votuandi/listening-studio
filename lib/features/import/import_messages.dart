import '../../core/import/import_file.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';

extension ImportExceptionMessage on ImportException {
  String message(AppLocalizations l10n) => switch (failure) {
    ImportFailure.tooLarge => l10n.importTooLarge,
    ImportFailure.tooLong => l10n.importTooLong(wordCount!, maxPassageWords),
    ImportFailure.empty => l10n.importEmpty,
    ImportFailure.unreadable => l10n.importUnreadable,
  };
}
