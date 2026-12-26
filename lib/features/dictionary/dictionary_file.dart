import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' hide Pronunciation;

import '../../core/device/share_sheet.dart';
import '../../core/import/dictionary_csv.dart';
import '../../core/import/import_file.dart';
import '../../data/providers.dart';
import '../../data/repositories/pronunciation_repository.dart';
import '../../domain/dictionary_check.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import '../import/import_messages.dart';

/// Lưu cả từ điển ra tệp .csv qua share sheet.
Future<void> exportDictionary(
  BuildContext context,
  WidgetRef ref,
  List<ReadingRule> rules,
) async {
  final l10n = AppLocalizations.of(context);
  final csv = buildDictionaryCsv(rules, (
    word: l10n.dictionaryWord,
    reading: l10n.dictionaryReading,
    matchCase: l10n.dictionaryMatchCase,
    yes: l10n.dictionaryCsvYes,
  ));
  final shared = await shareTemporaryFile(
    ref.read(shareSheetProvider),
    dictionaryCsvName,
    utf8.encode(csv),
    mimeType: csvMimeType,
  );
  if (!shared && context.mounted) {
    showAppToast(context, l10n.dictionaryExportFailed);
  }
}

/// Chọn tệp .csv và đưa vào từ điển. Có dòng hỏng thì báo số dòng; có từ trùng
/// với từ điển thì hỏi ghi đè hay giữ mục đang có.
Future<void> importDictionary(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final repository = ref.read(pronunciationRepositoryProvider);
  try {
    final file = await ref.read(pickDictionaryFileProvider)();
    if (file == null) return;
    final (:rules, :broken, :repeated) = await readDictionaryFile(file);
    final current = <String, List<ReadingRule>>{};
    for (final rule in await repository.getAll()) {
      (current[dictionaryKey(rule.word)] ??= []).add(rule);
    }
    if (!context.mounted) return;
    final skipped = [
      if (broken.isNotEmpty) l10n.dictionaryImportBroken(_lines(broken)),
      if (repeated.isNotEmpty) l10n.dictionaryImportRepeated(_lines(repeated)),
    ];
    if (rules.isEmpty) {
      return await showMessageDialog(
        context,
        title: l10n.dictionaryImportNothing,
        message: skipped.join('\n'),
        icon: Icons.warning_amber_rounded,
      );
    }
    final conflicts = rules
        .where(
          (rule) =>
              current[dictionaryKey(rule.word)]?.any(
                (old) => old != rule && sameWord(old, rule),
              ) ??
              false,
        )
        .length;
    var overwrite = false;
    if (conflicts > 0 || skipped.isNotEmpty) {
      final choice = await showChoiceDialog(
        context,
        icon: Icons.file_upload_outlined,
        warning: skipped.isNotEmpty,
        title: l10n.dictionaryImportTitle(rules.length),
        message: [
          if (conflicts > 0) l10n.dictionaryImportConflicts(conflicts),
          ...skipped,
        ].join('\n'),
        primary: conflicts > 0
            ? (label: l10n.dictionaryImportKeep, value: false)
            : (label: l10n.dictionaryImport, value: false),
        secondary: conflicts > 0
            ? (label: l10n.dictionaryImportOverwrite, value: true)
            : null,
        cancelLabel: l10n.actionCancel,
      );
      if (choice == null) return;
      overwrite = choice;
    }
    final (:written, :sentences) = await repository.import(
      rules,
      overwrite: overwrite,
    );
    if (!context.mounted) return;
    showAppToast(
      context,
      written == 0
          ? l10n.dictionaryImportedNone
          : l10n.dictionaryImported(written, sentences),
    );
  } on DictionaryFullException catch (error) {
    if (!context.mounted) return;
    await showMessageDialog(
      context,
      title: l10n.dictionaryImportTooMany,
      message: l10n.dictionaryImportTooManyMessage(
        maxDictionaryEntries,
        error.count,
      ),
      icon: Icons.warning_amber_rounded,
    );
  } on ImportException catch (error) {
    logImportError(ImportSource.picker, error);
    if (context.mounted) showImportFailure(context, error);
  } on Exception catch (error) {
    logImportError(ImportSource.picker, error);
    if (context.mounted) showAppToast(context, l10n.dictionaryNotSaved);
  }
}

/// Tệp hỏng nhiều thì vài dòng đầu là đủ để tìm ra lỗi.
String _lines(List<int> numbers) => numbers.length <= _shownLines
    ? numbers.join(', ')
    : '${numbers.take(_shownLines).join(', ')}, … (${numbers.length})';
const _shownLines = 10;
