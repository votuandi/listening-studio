import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' show TagOptions;

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/import/import_file.dart';
import '../../core/import/passage_import.dart';
import '../../data/providers.dart';
import '../../domain/passage.dart';
import '../../domain/project.dart';
import '../../domain/reading_time.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import '../../ui/warning_box.dart';
import '../dictionary/fix_reading.dart';
import '../import/import_messages.dart';
import '../render/create_audio.dart';
import 'autosave.dart';
import 'cast_voices_sheet.dart';
import 'editor_parts.dart';
import 'lesson_settings_sheet.dart';
import 'narrator_card.dart';
import 'project_voices.dart';
import 'sentence_preview_screen.dart';
import 'tag_bar.dart';
import 'tag_editing.dart';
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
  late final _body = TagTextController(text: widget.text);
  final _bodyFocus = FocusNode();
  late final _history = TextHistory(_body.value);
  late final Autosave<String> _autosave;
  late final AppLifecycleListener _lifecycle;
  late String _text = widget.text;
  late Passage _passage = Passage(_text, tags: widget.project.settings.tags);

  /// Đang chờ đo lại bài dài.
  Timer? _measuring;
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
    _measuring?.cancel();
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
    _measure();
  }

  TagOptions get _tags =>
      (ref.read(lessonTuningProvider(widget.project.id))?.settings ??
              widget.project.settings)
          .tags;

  static const _measureDelay = Duration(milliseconds: 250);

  /// Đo lại sau khi chữ đổi. Bài dài mất nhiều khung hình, nên đo ở isolate khác
  /// và cách nhau một quãng; trong lúc đó màn còn hiện số cũ. Vì vậy nút Tạo âm
  /// thanh và Xem trước tự kiểm lại chữ đang có.
  void _measure() {
    if (_text.length <= maxInstantLength) {
      _measuring?.cancel();
      _measuring = null;
      setState(() => _passage = Passage(_text, tags: _tags));
      return;
    }
    // Không dời hẹn khi gõ tiếp, để gõ liên tục vẫn thấy số mới.
    _measuring ??= Timer(_measureDelay, () async {
      final passage = await Passage.measure(_text, _tags);
      if (!mounted) return;
      _measuring = null;
      if (_text.length > maxInstantLength) setState(() => _passage = passage);
      if (_passage.text != _text) _measure();
    });
    // Nút hoàn tác và trạng thái lưu vẫn phải đổi ngay.
    setState(() {});
  }

  void _restore(TextEditingValue value) {
    _body.value = value;
    revealCaret(_body, _bodyFocus);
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
      if (await saveBeforeLeaving(context, _autosave.flush) && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _leaving = false;
    }
  }

  Future<void> _openVoices() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Câu nghe thử lấy từ những gì đã lưu.
    if (!await _autosave.flush() || !mounted) return;
    await showCastVoicesSheet(context, widget.project.id);
  }

  /// Bảng cài đặt gần nhất, xong khi nó đã đóng và lưu.
  Future<void>? _settings;

  Future<void> _openSettings() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Thời lượng ước tính lấy từ những gì đã lưu.
    if (!await _autosave.flush() || !mounted) return;
    await (_settings = showLessonSettingsSheet(context, widget.project.id));
  }

  Future<void> _openPreview() async {
    // Bài dài vừa gõ có thể chưa đo xong.
    final passage = _passage.text == _text
        ? _passage
        : await Passage.measure(_text, _tags);
    if (!mounted || passage.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SentencePreviewScreen(widget.project.id, passage),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.watch(assignMissingVoicesProvider(widget.project.id));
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
              IconButton(
                onPressed: _openSettings,
                tooltip: l10n.lessonSettingsTitle,
                icon: const Icon(Icons.settings_outlined),
              ),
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
              EditorStats(
                countLabel: l10n.editorSentenceCount(
                  _passage.paragraphs.length,
                  _passage.sentenceCount,
                ),
                wordCount: _passage.wordCount,
                duration: _passage.estimatedDuration(
                  ref
                          .watch(lessonTuningProvider(widget.project.id))
                          ?.settings ??
                      widget.project.settings,
                ),
                audioStatus: ref.watch(
                  projectAudioStatusProvider(widget.project.id),
                ),
              ),
              NarratorCard(widget.project.id, onTap: _openVoices),
              if (_passage.isTooLong)
                WarningBox(tooLongMessage(l10n, _passage.wordCount)),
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

  Future<void> _fixReading(String word) => fixReading(
    context,
    ref,
    word,
    save: _autosave.flush,
    voice: ref
        .read(projectVoicesProvider(widget.project.id))
        .value
        ?.readers
        .firstOrNull
        ?.spoken,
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
        contextMenuBuilder: (_, editable) =>
            readingContextMenu(editable, onFixReading: _fixReading),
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
          TagBar(
            controller: _body,
            focusNode: _bodyFocus,
            beforeInsert: _history.startStep,
            afterInsert: _history.startStep,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  _autosave.status == AutosaveStatus.saved && _importing
                      ? l10n.importReading
                      : autosaveLabel(l10n, _autosave.status),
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
          CreateAudioButton(
            isEmpty: !_passage.isReadable,
            wordCount: _passage.wordCount,
            tagProblems: _passage.tagProblems,
            onShowTagProblem: () => showTagProblem(_body, _bodyFocus),
            onCreate: () => createAudio(
              context,
              ref,
              widget.project.id,
              save: () async {
                await _settings;
                return _autosave.flush();
              },
              onTagProblem: () => showTagProblem(_body, _bodyFocus),
            ),
          ),
        ],
      ),
    );
  }
}
