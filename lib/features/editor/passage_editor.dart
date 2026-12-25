import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/import/import_file.dart';
import '../../core/import/passage_import.dart';
import '../../data/providers.dart';
import '../../domain/passage.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_pill.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import '../import/import_messages.dart';
import '../library/library_labels.dart';
import 'autosave.dart';
import 'sentence_preview_screen.dart';
import 'text_history.dart';
import 'title_field.dart';

/// Khung soạn không thấp hơn mức này; thiếu chỗ thì cả màn cuộn.
const _minBodyHeight = 160.0;

/// Màn soạn đoạn văn: tiêu đề, số liệu, khung soạn tự lưu và nút tạo âm thanh.
class PassageEditor extends ConsumerStatefulWidget {
  const PassageEditor({
    required this.project,
    required this.text,
    required this.isNew,
    super.key,
  });

  final Project project;

  /// Nội dung đã lưu.
  final String text;
  final bool isNew;

  @override
  ConsumerState<PassageEditor> createState() => _PassageEditorState();
}

class _PassageEditorState extends ConsumerState<PassageEditor> {
  late final _body = TextEditingController(text: widget.text);
  final _bodyFocus = FocusNode();
  late final _history = TextHistory(_body.value);
  late final Autosave _autosave;
  late final AppLifecycleListener _lifecycle;
  late String _text = widget.text;
  late Passage _passage = Passage(_text);
  bool _leaving = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    final segments = ref.read(segmentRepositoryProvider);
    _autosave = Autosave(
      saved: widget.text,
      save: (text) => segments.savePassage(widget.project.id, text),
    )..addListener(() => setState(() {}));
    _body.addListener(_onBodyChanged);
    // Hệ điều hành có thể dừng app bất cứ lúc nào sau khi rời màn hình.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) unawaited(_autosave.flush());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _autosave.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  void _onBodyChanged() {
    // Di chuyển con trỏ cũng gọi vào đây.
    if (_body.text == _text) return;
    _text = _body.text;
    _history.record(_body.value);
    _autosave.change(_text);
    setState(() => _passage = Passage(_text));
  }

  void _restore(TextEditingValue value) {
    _body.value = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bodyFocus.context
          ?.findAncestorStateOfType<EditableTextState>()
          ?.bringIntoView(_body.selection.extent);
    });
  }

  void _undo() => _restore(_history.undo());

  void _redo() => _restore(_history.redo());

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final file = await ref.read(pickPassageFileProvider)();
      if (file == null) return;
      final (:text, :wordCount) = await readPassageFile(file);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final append = _body.text.trim().isEmpty
          ? false
          : await showChoiceDialog(
              context,
              icon: Icons.file_upload_outlined,
              warning: false,
              title: l10n.importChoiceTitle,
              message: l10n.importChoiceMessage(file.name, wordCount),
              primary: (label: l10n.importAppend, value: true),
              secondary: (label: l10n.importReplace, value: false),
              cancelLabel: l10n.actionCancel,
            );
      if (append == null || !mounted) return;
      final before = append ? '${_body.text.trimRight()}\n\n' : '';
      // Một bước hoàn tác riêng, để lấy lại được chữ cũ.
      _history.startStep();
      _restore(
        TextEditingValue(
          text: '$before$text',
          selection: TextSelection.collapsed(offset: before.length),
        ),
      );
      _history.startStep();
      showAppToast(context, l10n.importDone(wordCount));
    } on ImportException catch (error) {
      logImportError(ImportSource.picker, error);
      if (!mounted) return;
      showImportFailure(context, error);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  /// Lưu xong mới rời màn; không lưu được thì hỏi.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    try {
      while (!await _autosave.flush()) {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        final retry = await showChoiceDialog(
          context,
          icon: Icons.warning_amber_outlined,
          title: l10n.editorNotSaved,
          message: l10n.editorLeaveMessage,
          primary: (label: l10n.actionRetry, value: true),
          secondary: (label: l10n.editorLeave, value: false),
        );
        if (retry == null) return;
        if (!retry) break;
      }
      if (mounted) Navigator.of(context).pop();
    } finally {
      _leaving = false;
    }
  }

  void _openPreview() => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SentencePreviewScreen(_passage)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: _autosave.status == AutosaveStatus.saved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppBackgrounds.of(context).purple),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text(l10n.editorPassageTitle),
            actions: [
              PopupMenuButton<void>(
                tooltip: l10n.editorMenu,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    enabled: !_importing,
                    onTap: _import,
                    child: Text(l10n.importFile),
                  ),
                  PopupMenuItem(
                    enabled: !_passage.isEmpty,
                    onTap: _openPreview,
                    child: Text(l10n.sentencePreviewTitle),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(child: _content(l10n)),
                _bottomBar(l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(AppLocalizations l10n) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xxs,
          AppSpacing.screen,
          AppSpacing.sm,
        ),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              TitleField(widget.project, isNew: widget.isNew),
              _PassageInfo(_passage),
              if (_passage.isTooLong) _Warning(_tooLongMessage(l10n)),
            ],
          ),
        ),
      ),
      SliverLayoutBuilder(
        builder: (context, constraints) => SliverToBoxAdapter(
          child: Container(
            height: max(
              _minBodyHeight,
              constraints.viewportMainAxisExtent -
                  constraints.precedingScrollExtent,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: _bodyField(l10n),
          ),
        ),
      ),
    ],
  );

  Widget _bodyField(AppLocalizations l10n) => Actions(
    // Phím tắt của bàn phím rời dùng chung lịch sử với hai nút.
    actions: {
      UndoTextIntent: CallbackAction<UndoTextIntent>(onInvoke: (_) => _undo()),
      RedoTextIntent: CallbackAction<RedoTextIntent>(onInvoke: (_) => _redo()),
    },
    child: Semantics(
      label: l10n.editorBodyLabel,
      child: TextField(
        controller: _body,
        focusNode: _bodyFocus,
        autofocus: widget.isNew,
        expands: true,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        textAlignVertical: TextAlignVertical.top,
        decoration: InputDecoration(
          hintText: l10n.editorBodyHint,
          hintMaxLines: 5,
        ),
      ),
    ),
  );

  Widget _bottomBar(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final failed = _autosave.status == AutosaveStatus.failed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  switch (_autosave.status) {
                    AutosaveStatus.saved when _importing => l10n.importReading,
                    AutosaveStatus.saved => l10n.editorSaved,
                    AutosaveStatus.pending => l10n.editorSaving,
                    AutosaveStatus.failed => l10n.editorNotSaved,
                  },
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: failed
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (failed)
                IconButton(
                  onPressed: _autosave.flush,
                  tooltip: l10n.actionRetry,
                  icon: const Icon(Icons.refresh),
                ),
              IconButton(
                onPressed: _history.canUndo ? _undo : null,
                tooltip: l10n.editorUndo,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                onPressed: _history.canRedo ? _redo : null,
                tooltip: l10n.editorRedo,
                icon: const Icon(Icons.redo),
              ),
            ],
          ),
          _createButton(l10n),
        ],
      ),
    );
  }

  Widget _createButton(AppLocalizations l10n) {
    final blocked = _passage.isEmpty
        ? l10n.editorCreateEmpty
        : _passage.isTooLong
        ? _tooLongMessage(l10n)
        : null;
    final button = AppButton(
      label: l10n.editorCreateAudio,
      icon: Icons.graphic_eq,
      size: AppButtonSize.large,
      onPressed: blocked == null
          ? () => showAppToast(context, l10n.editorCreateUnavailable)
          : null,
    );
    if (blocked == null) return button;
    return Tooltip(
      message: blocked,
      triggerMode: TooltipTriggerMode.tap,
      child: button,
    );
  }

  String _tooLongMessage(AppLocalizations l10n) =>
      l10n.editorTooLong(maxPassageWords, _passage.wordCount - maxPassageWords);
}

/// Số đoạn, câu, từ và thời lượng ước tính.
class _PassageInfo extends StatelessWidget {
  const _PassageInfo(this.passage);

  final Passage passage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xxs,
      children: [
        AppPill(
          label: l10n.editorSentenceCount(
            passage.paragraphs.length,
            passage.sentenceCount,
          ),
          background: scheme.primaryContainer,
          foreground: scheme.onPrimaryContainer,
        ),
        AppPill(
          label: l10n.editorWordCount(passage.wordCount),
          background: passage.isTooLong
              ? scheme.errorContainer
              : scheme.primaryContainer,
          foreground: passage.isTooLong
              ? scheme.onErrorContainer
              : scheme.onPrimaryContainer,
        ),
        AppPill(
          label: l10n.editorDuration(minutesSeconds(passage.estimatedDuration)),
          background: colors.audioReady,
          foreground: colors.onAudioReady,
        ),
      ],
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.warning,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(color: colors.warningBorder, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(Icons.warning_amber_outlined, color: colors.onWarning),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall!
                      .copyWith(color: colors.onWarning),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
