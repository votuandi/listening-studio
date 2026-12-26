import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' hide Pronunciation;

import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../domain/dictionary_check.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import 'pronunciation_dialog.dart';

/// Từ đang chọn trong [value] để sửa cách đọc; null khi chưa chọn gì, khi chọn
/// quá dài hoặc chạm vào tag, vì từ điển không áp cho chữ trong tag.
String? selectedWord(TextEditingValue value) {
  final TextEditingValue(:text, :selection) = value;
  if (!selection.isValid || selection.isCollapsed) return null;
  final selected = selection.textInside(text);
  if (selected.length > maxDictionaryText * 2) return null;
  // Hệ điều hành chọn cả "Nguyen's" và dấu câu dính liền.
  var word = tidyDictionaryText(selected).replaceAll(_edges, '');
  if (foldQuotes(word).toLowerCase().endsWith("'s")) {
    word = word.substring(0, word.length - 2);
  }
  // Dấu chấm cuối câu, không phải của "U.S.".
  if (word.indexOf('.') == word.length - 1 && word.isNotEmpty) {
    word = word.substring(0, word.length - 1);
  }
  if (!isUsableText(word) || selected.trim().contains('\n')) return null;
  final touchesTag = parseTags(text).any(
    (tag) =>
        tag.problem == null &&
        tag.start < selection.end &&
        selection.start < tag.end,
  );
  return touchesTag ? null : word;
}

final _edges = RegExp(r'''^[\s"'“”‘’ʼ＇(,.;:!?]+|[\s"'“”‘’ʼ＇),;:!?]+$''');

/// Menu chọn chữ của hệ thống, thêm "Sửa cách đọc" ở đầu khi có từ đang chọn.
Widget readingContextMenu(
  EditableTextState editable, {
  required ValueChanged<String> onFixReading,
}) {
  final l10n = AppLocalizations.of(editable.context);
  final word = selectedWord(editable.textEditingValue);
  void fix() {
    editable.hideToolbar();
    // Còn chọn thì chữ gõ tiếp đè lên từ này, và giữ lại đúng từ này không mở
    // được menu.
    final controller = editable.widget.controller;
    controller.selection = TextSelection.collapsed(
      offset: controller.selection.end,
    );
    onFixReading(word!);
  }

  if (SystemContextMenu.isSupportedByField(editable)) {
    return SystemContextMenu.editableText(
      editableTextState: editable,
      items: [
        if (word != null)
          IOSSystemContextMenuItemCustom(
            title: l10n.dictionaryFixReading,
            onPressed: fix,
          ),
        ...SystemContextMenu.getDefaultItems(editable),
      ],
    );
  }
  return AdaptiveTextSelectionToolbar.buttonItems(
    anchors: editable.contextMenuAnchors,
    buttonItems: [
      if (word != null)
        ContextMenuButtonItem(label: l10n.dictionaryFixReading, onPressed: fix),
      ...editable.contextMenuButtonItems,
    ],
  );
}

/// Mở hộp thoại cho [word], là mục đang có nếu từ này đã nằm trong từ điển.
/// [save] lưu chữ đang gõ trước, để số câu cần tạo lại tính trên chữ mới nhất.
Future<void> fixReading(
  BuildContext context,
  WidgetRef ref,
  String word, {
  required Future<bool> Function() save,
  TtsVoice? voice,
}) async {
  final repository = ref.read(pronunciationRepositoryProvider);
  final List<ReadingRule> rules;
  try {
    await save();
    rules = await repository.getAll();
  } on Exception {
    if (context.mounted) {
      showAppToast(context, AppLocalizations.of(context).dictionaryNotLoaded);
    }
    return;
  }
  if (!context.mounted) return;
  final wanted = (word: word, reading: '', matchCase: false);
  final same = rules.where((rule) => sameWord(rule, wanted)).toList();
  await showPronunciationDialog(
    context,
    rule:
        same.where((rule) => rule.word == word).firstOrNull ??
        same.where((rule) => !rule.matchCase).firstOrNull,
    word: word,
    voice: voice,
  );
}
