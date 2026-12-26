import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' hide Pronunciation;

import '../../app/theme/app_dimensions.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../data/repositories/pronunciation_repository.dart';
import '../../domain/dictionary_check.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text_field.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import '../voices/voice_preview.dart';
import '../voices/voice_tile.dart';

enum _Change { added, updated, deleted }

/// Thêm một mục vào từ điển phát âm, hoặc sửa [rule]. [word] điền sẵn từ gốc của
/// mục mới. Nghe thử bằng [voice], mặc định là giọng đầu tiên của gói đang dùng.
/// Lưu xong thì báo số câu cần tạo lại.
Future<void> showPronunciationDialog(
  BuildContext context, {
  ReadingRule? rule,
  String word = '',
  TtsVoice? voice,
}) async {
  final container = ProviderScope.containerOf(context);
  final change = await showDialog<(_Change, int)>(
    context: context,
    builder: (_) => _PronunciationDialog(rule: rule, word: word, voice: voice),
  );
  stopVoicePreview(container);
  if (change == null || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final (kind, sentences) = change;
  showAppToast(context, switch (kind) {
    _Change.added => l10n.dictionaryAdded(sentences),
    _Change.updated => l10n.dictionaryUpdated(sentences),
    _Change.deleted => l10n.dictionaryDeleted(sentences),
  });
}

class _PronunciationDialog extends ConsumerStatefulWidget {
  const _PronunciationDialog({
    required this.rule,
    required this.word,
    required this.voice,
  });

  final ReadingRule? rule;
  final String word;
  final TtsVoice? voice;

  @override
  ConsumerState<_PronunciationDialog> createState() =>
      _PronunciationDialogState();
}

class _PronunciationDialogState extends ConsumerState<_PronunciationDialog>
    with VoicePreviewing {
  late final _word = TextEditingController(
    text: widget.rule?.word ?? widget.word,
  );
  late final _reading = TextEditingController(text: widget.rule?.reading);
  late bool _matchCase = widget.rule?.matchCase ?? false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _word.dispose();
    _reading.dispose();
    super.dispose();
  }

  @override
  void showPreviewMessage(String message) => setState(() => _message = message);

  ReadingRule get _typed => (
    word: tidyDictionaryText(_word.text),
    reading: tidyDictionaryText(_reading.text),
    matchCase: _matchCase,
  );

  Future<void> _run(_Change change, Future<int> Function() write) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final sentences = await write();
      if (mounted) Navigator.of(context).pop((change, sentences));
    } on DuplicateWordException catch (error) {
      if (mounted) _message = _duplicate(error.existing);
    } on DictionaryFullException {
      if (mounted) {
        _message = AppLocalizations.of(context)
            .dictionaryFull(maxDictionaryEntries);
      }
    } on Exception {
      if (mounted) _message = AppLocalizations.of(context).dictionaryNotSaved;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _save() {
    if (!_canSave) return;
    _run(
      widget.rule == null ? _Change.added : _Change.updated,
      () => ref
          .read(pronunciationRepositoryProvider)
          .save(_typed, replacing: widget.rule?.word),
    );
  }

  Future<void> _delete(ReadingRule rule) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      icon: Icons.delete_outline,
      title: l10n.dictionaryDeleteTitle(rule.word),
      message: l10n.dictionaryDeleteMessage,
      confirmLabel: l10n.dictionaryDelete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _run(
      _Change.deleted,
      () => ref.read(pronunciationRepositoryProvider).delete(rule.word),
    );
  }

  String _duplicate(ReadingRule rule) =>
      AppLocalizations.of(context).dictionaryDuplicate(rule.word, rule.reading);

  /// Mục khác đang giữ từ gốc vừa gõ.
  ReadingRule? _existing;

  /// Ô trống thì chưa phải lỗi, chỉ chưa lưu được.
  String? _problem(String text) {
    final l10n = AppLocalizations.of(context);
    final tidy = tidyDictionaryText(text);
    if (tidy.isEmpty) return null;
    if (tidy.length > maxDictionaryText) {
      return l10n.dictionaryTooLong(maxDictionaryText);
    }
    return isUsableText(tidy) ? null : l10n.dictionaryUnusable;
  }

  bool get _canSave =>
      !_busy &&
      _existing == null &&
      isUsableText(_typed.word) &&
      isUsableText(_typed.reading);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    listenForUnknownWords();
    final typed = _typed;
    _existing = ref
        .watch(dictionaryIndexProvider)
        .value
        ?.sameAs(typed)
        .where((rule) => rule.word != widget.rule?.word)
        .firstOrNull;
    final preview = (word: typed.word, reading: typed.reading);
    final wordError = switch (_existing) {
      final existing? => _duplicate(existing),
      null => _problem(_word.text),
    };
    return AppDialog(
      title: widget.rule == null
          ? l10n.dictionaryAddTitle
          : l10n.dictionaryEditTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          AppTextField(
            label: l10n.dictionaryWord,
            controller: _word,
            autofocus: _word.text.isEmpty,
            error: wordError,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _message = null),
          ),
          AppTextField(
            label: l10n.dictionaryReading,
            controller: _reading,
            autofocus: _word.text.isNotEmpty,
            hint: l10n.dictionaryReadingHint,
            error: _problem(_reading.text),
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() => _message = null),
            onSubmitted: (_) => _save(),
          ),
          Row(
            spacing: AppSpacing.sm,
            children: [
              TextPreviewButton(
                playback: watchPlayback(ref, preview),
                playLabel: l10n.dictionaryPlayTyped,
                stopLabel: l10n.dictionaryStopTyped,
                onPressed: isUsableText(typed.reading)
                    ? () {
                        setState(() => _message = null);
                        toggleReadingPreview(preview, voice: widget.voice);
                      }
                    : null,
              ),
              Expanded(
                child: Text(
                  l10n.dictionaryPlayHint,
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          SwitchListTile(
            value: _matchCase,
            onChanged: (value) => setState(() => _matchCase = value),
            contentPadding: EdgeInsets.zero,
            title: Text(
              l10n.dictionaryMatchCase,
              style: theme.textTheme.labelMedium,
            ),
            subtitle: Text(l10n.dictionaryMatchCaseHint),
          ),
          if (_message case final message?)
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: AppButton(
                  label: l10n.actionCancel,
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Expanded(
                child: AppButton(
                  label: l10n.actionSave,
                  size: AppButtonSize.medium,
                  onPressed: _canSave ? _save : null,
                ),
              ),
            ],
          ),
          if (widget.rule case final rule?)
            TextButton.icon(
              onPressed: _busy ? null : () => _delete(rule),
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.dictionaryDeleteEntry),
            ),
        ],
      ),
    );
  }
}
