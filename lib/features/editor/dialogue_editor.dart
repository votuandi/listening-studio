import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart'
    show TagOptions, countTagProblems, isReadable, parseTags;

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/import/dialogue_import.dart';
import '../../core/import/import_file.dart';
import '../../core/tts/assigned_voices.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../data/repositories/segment_repository.dart';
import '../../domain/character.dart';
import '../../domain/dialogue.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/passage.dart';
import '../../domain/project.dart';
import '../../domain/reading_time.dart';
import '../../domain/segment.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_toast.dart';
import '../../ui/confirm_dialog.dart';
import '../../ui/dialogue_bubble.dart';
import '../../ui/empty_state.dart';
import '../../ui/warning_box.dart';
import '../dictionary/fix_reading.dart';
import '../import/dialogue_template_controller.dart';
import '../import/import_messages.dart';
import '../import/import_preview_screen.dart';
import '../library/library_labels.dart';
import '../render/create_audio.dart';
import '../voices/voice_preview.dart';
import '../voices/voice_tile.dart';
import 'autosave.dart';
import 'cast_voices_sheet.dart';
import 'character_strip.dart';
import 'dialogue_composer.dart';
import 'dialogue_controller.dart';
import 'editor_parts.dart';
import 'lesson_settings_sheet.dart';
import 'project_voices.dart';
import 'tag_editing.dart';
import 'title_field.dart';

const _undoDuration = Duration(seconds: 5);

/// Màn soạn hội thoại: tiêu đề, dải nhân vật, số liệu, các lượt thoại và thanh
/// soạn ở đáy. Thêm, xoá, đổi chỗ, đổi người nói được ghi ngay; chữ đang gõ thì
/// tự lưu như màn soạn đoạn văn.
class DialogueEditor extends ConsumerStatefulWidget {
  const DialogueEditor(
    this.project, {
    this.draft = emptyTurnDraft,
    this.isNew = false,
    super.key,
  });

  final Project project;

  /// Lượt gõ dở từ lần mở trước.
  final TurnDraft draft;
  final bool isNew;

  @override
  ConsumerState<DialogueEditor> createState() => _DialogueEditorState();
}

class _DialogueEditorState extends ConsumerState<DialogueEditor>
    with VoicePreviewing, TextPreviewing {
  late final SegmentRepository _segments;
  late final Autosave<TurnDraft> _draftSave;
  late final AppLifecycleListener _lifecycle;
  late final _line = TagTextController(text: widget.draft.text);
  final _lineFocus = FocusNode();
  final _scroll = ScrollController();
  double _viewport = 0;

  /// Các lượt đang hiện, đi trước DB trong lúc [_writes] còn việc chưa ghi
  /// xong. Null khi chưa đọc xong.
  List<Segment>? _turns;

  /// Số tag sai của từng lượt theo id, chỉ gồm lượt có tag sai.
  Map<int, int> _tagProblems = const {};

  /// Độ dài của từng lượt theo id.
  Map<int, (String, TagOptions, TextSize)> _sizes = {};
  int _writes = 0;

  /// Đổi mỗi lần ghi hỏng, để lượt vừa bị vuốt đi hiện lại được.
  int _failures = 0;

  /// Người nói giáo viên tự chọn cho lượt kế tiếp.
  late int? _speakerId = widget.draft.speakerId;

  /// Người nói của lượt vừa thêm mà [_turns] chưa có.
  int? _addedSpeakerId;
  Future<void>? _adding;

  _TurnEdit? _edit;
  final _editKey = GlobalKey();
  bool _leaving = false;
  bool _importing = false;

  int get _projectId => widget.project.id;

  @override
  void initState() {
    super.initState();
    _segments = ref.read(segmentRepositoryProvider);
    _draftSave = Autosave(
      saved: widget.draft,
      save: (draft) => _segments.saveDraft(_projectId, draft),
    )..addListener(_onAutosave);
    _line.addListener(_onDraftChanged);
    // Hệ điều hành có thể dừng app bất cứ lúc nào sau khi rời màn hình.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) unawaited(_flush());
      },
    );
    ref.listenManual(projectTurnsProvider(_projectId), (_, turns) {
      if (turns.value case final turns? when _writes == 0) _show(turns);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _edit?.dispose();
    _draftSave.dispose();
    _line.dispose();
    _lineFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void showPreviewMessage(String message) => showAppToast(context, message);

  /// Lượt nào phải đọc lại.
  bool Function(Segment turn) _mustRead = (_) => false;
  late LessonTuning _tuning = LessonTuning(widget.project.settings);

  /// Giọng đang đọc cho từng nhân vật.
  Map<int, TtsVoice> _voices = const {};

  PreviewText _previewOf(Segment turn) => (
    id: turn.id,
    text: turn.content,
    voiceId: _voices[turn.characterId]?.id,
    speed: _tuning.speedOf(turn.characterId),
    tags: _tuning.settings.tags,
  );

  /// Nghe đúng chữ đang có, kể cả chữ vừa gõ chưa kịp tự lưu.
  Future<void> _play(Segment turn) async {
    var heard = turn;
    if (_edit case final edit? when edit.turnId == turn.id) {
      await edit.save.flush();
      if (!mounted) return;
      heard = turn.copyWith(content: edit.content);
      _showEdited(edit);
      // Chữ gõ thêm trong lúc lưu có thể không còn gì để đọc, nút đã ẩn.
      if (!isReadable(heard.content)) return;
    }
    await toggleTextPreview(_previewOf(heard));
  }

  /// Đưa chữ đang sửa vào danh sách, không chờ stream.
  void _showEdited(_TurnEdit edit) => _show([
    for (final turn in _turns!)
      turn.id == edit.turnId ? turn.copyWith(content: edit.content) : turn,
  ]);

  void _onAutosave() => setState(() {});

  void _onDraftChanged() =>
      _draftSave.change((speakerId: _speakerId, text: _line.text));

  AutosaveStatus get _status {
    final all = {_draftSave.status, ?_edit?.save.status};
    return [
      AutosaveStatus.failed,
      AutosaveStatus.pending,
    ].firstWhere(all.contains, orElse: () => AutosaveStatus.saved);
  }

  /// Lưu mọi chữ đang gõ. Lượt đang thêm mà hỏng thì chữ quay lại ô nhập, nên
  /// chờ nó xong trước.
  Future<bool> _flush() async {
    await _adding;
    final saved = await Future.wait([_draftSave.flush(), ?_edit?.save.flush()]);
    return !saved.contains(false);
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (await saveBeforeLeaving(context, _flush) && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _leaving = false;
    }
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final file = await ref.read(pickDialogueFileProvider)();
      if (file == null) return;
      final sheets = await readDialogueFile(file);
      // Chữ đang sửa phải nằm trong máy trước khi thay hay nối lượt thoại.
      if (!mounted || !await _flush() || !await _finishEdit()) return;
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final append = _turns!.isEmpty
          ? false
          : await showChoiceDialog(
              context,
              icon: Icons.file_upload_outlined,
              warning: false,
              title: l10n.importChoiceTitle,
              message: l10n.importDialogueChoiceMessage(file.name),
              primary: (label: l10n.importAppend, value: true),
              secondary: (label: l10n.importReplace, value: false),
              cancelLabel: l10n.actionCancel,
            );
      if (append == null || !mounted) return;
      final cast = await ref.read(projectCharactersProvider(_projectId).future);
      if (!mounted) return;
      final count = await showImportPreview(
        context,
        fileName: file.name,
        sheets: sheets,
        cast: cast,
        append: append,
        onImport: (turns) => _write(
          () => _segments.importTurns(_projectId, turns, append: append),
        ),
      );
      if (count == null || !mounted) return;
      showAppToast(context, l10n.importDialogueDone(count));
    } on ImportException catch (error) {
      logImportError(ImportSource.picker, error);
      if (mounted) showImportFailure(context, error);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _openVoices() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Câu nghe thử lấy từ những gì đã lưu.
    if (!await _flush() || !mounted) return;
    await showCastVoicesSheet(context, _projectId);
  }

  Future<void> _fixReading(String word, int? speakerId) =>
      fixReading(context, ref, word, save: _flush, voice: _voices[speakerId]);

  /// Bảng cài đặt gần nhất, xong khi nó đã đóng và lưu.
  Future<void>? _settings;

  Future<void> _openSettings() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // Thời lượng ước tính lấy từ những gì đã lưu.
    if (!await _flush() || !mounted) return;
    await (_settings = showLessonSettingsSheet(context, _projectId));
  }

  void _show(List<Segment> turns) => setState(() {
    _turns = [...turns];
    final known = _sizes;
    _sizes = {for (final turn in turns) turn.id: ?known[turn.id]};
    _tagProblems = {
      for (final turn in turns)
        if (countTagProblems(turn.content) case final count when count > 0)
          turn.id: count,
    };
    // Lượt đang sửa mất theo nhân vật vừa xoá.
    if (_edit case final edit? when !turns.any((t) => t.id == edit.turnId)) {
      _closeEdit();
    }
  });

  /// Ghi một thay đổi đã hiện trên màn. Hỏng thì báo và trả màn về đúng những
  /// gì đang có trong máy. Vẫn chạy được sau khi rời màn.
  Future<bool> _write(Future<void> Function() change) async {
    _writes++;
    var written = false;
    List<Segment>? turns;
    try {
      await change();
      written = true;
    } on Exception {
      _failures++;
      if (mounted) {
        showAppToast(context, AppLocalizations.of(context).dialogueNotSaved);
      }
    }
    try {
      turns = await _segments.getByProject(_projectId);
    } on Exception {
      // Danh sách tự cập nhật ở lần phát kế tiếp của stream.
    }
    _writes--;
    if (mounted && _writes == 0) {
      _addedSpeakerId = null;
      if (turns != null) _show(turns);
    }
    return written;
  }

  Character _draftSpeaker(List<Character> cast) =>
      cast.where((c) => c.id == _speakerId).firstOrNull ??
      nextSpeaker(cast, _addedSpeakerId ?? _turns?.lastOrNull?.characterId);

  Future<void> _add(Character speaker) async {
    final text = _line.text.trim();
    setState(() {
      _speakerId = null;
      _addedSpeakerId = speaker.id;
    });
    _line.clear();
    _lineFocus.requestFocus();
    final added = await _write(
      () => _segments.addTurn(
        projectId: _projectId,
        speakerId: speaker.id,
        content: text,
      ),
    );
    if (!mounted) return;
    if (added) {
      unawaited(_draftSave.flush());
      return _scrollToEnd();
    }
    final typed = _line.text;
    setState(() => _speakerId = speaker.id);
    final restored = typed.isEmpty ? text : '$text\n$typed';
    _line.value = TextEditingValue(
      text: restored,
      selection: TextSelection.collapsed(offset: restored.length),
    );
  }

  void _move(int from, int to) {
    final turn = _turns![from];
    setState(() => _turns!.insert(to, _turns!.removeAt(from)));
    unawaited(_write(() => _segments.move(turn.id, to)));
  }

  void _delete(Segment turn) {
    final l10n = AppLocalizations.of(context);
    final index = _turns!.indexWhere((t) => t.id == turn.id);
    if (index < 0) return;
    // Hoàn tác trả lại cả chữ vừa sửa mà chưa kịp lưu.
    final edit = _edit?.turnId == turn.id ? _edit : null;
    final removed = turn.copyWith(content: edit?.content);
    _show([..._turns!]..removeAt(index));
    final deleted = _write(() => _segments.delete(turn.id));
    showAppToast(
      context,
      l10n.dialogueDeleted,
      duration: _undoDuration,
      action: (
        label: l10n.editorUndo,
        onPressed: () async {
          if (await deleted) {
            await _write(() => _segments.restore(removed, index));
          }
        },
      ),
    );
  }

  Future<void> _startEdit(int turnId) async {
    if (_edit?.turnId == turnId) return _edit!.focus.requestFocus();
    while (_edit != null) {
      if (!await _finishEdit()) return;
    }
    final turn = _turns?.where((t) => t.id == turnId).firstOrNull;
    if (!mounted || turn == null) return;
    setState(
      () => _edit = _TurnEdit(
        turn,
        (content) => _segments.setContent(turnId, content),
      )..save.addListener(_onAutosave),
    );
    // Nút nghe của lượt này theo chữ đang gõ.
    final edit = _edit!;
    var canHear = isReadable(edit.content);
    edit.line.addListener(() {
      final now = isReadable(edit.content);
      if (now == canHear || _edit != edit) return;
      setState(() => canHear = now);
    });
  }

  Future<void> _create() async {
    // Chữ vừa gõ có thể chưa kịp vào [_turns].
    if (_edit case final edit? when countTagProblems(edit.content) > 0) {
      showTagProblem(edit.line, edit.focus);
      return;
    }
    await createAudio(
      context,
      ref,
      _projectId,
      save: () async {
        await _settings;
        return _flush();
      },
      onTagProblem: () {
        if (_edit case final edit?) _showEdited(edit);
        unawaited(_showTagProblem());
      },
    );
  }

  /// Mở lượt có tag sai để sửa, con trỏ nằm ngay ở tag đó. Bấm tiếp thì sang tag
  /// sai kế tiếp.
  Future<void> _showTagProblem() async {
    final turns = _turns!;
    final from = turns.indexWhere((t) => t.id == _edit?.turnId);
    if (_edit case final edit? when edit.focus.hasFocus) {
      final caret = edit.line.selection.extentOffset;
      final hasMore = parseTags(edit.line.text)
          .any((tag) => tag.problem != null && tag.end > caret);
      if (hasMore) {
        showTagProblem(edit.line, edit.focus);
        return;
      }
    }
    final index = [
      for (var i = 1; i <= turns.length; i++) (from + i) % turns.length,
    ].where((i) => _tagProblems.containsKey(turns[i].id)).firstOrNull;
    if (index == null) return;
    await _startEdit(turns[index].id);
    final edit = _edit;
    if (!mounted || edit == null || edit.turnId != turns[index].id) return;
    // Ô nhập của lượt này còn chưa vẽ.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _edit == edit) showTagProblem(edit.line, edit.focus);
    });
    _revealEdit(index);
  }

  /// Lượt ở xa chưa được vẽ, nên nhảy tới chỗ ước lượng rồi mới cuộn chính xác.
  void _revealEdit(int index, [int tries = 5]) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients || tries == 0) return;
        if (_editKey.currentContext case final turn?) {
          unawaited(Scrollable.ensureVisible(turn, alignment: 0.5));
          return;
        }
        final position = _scroll.position;
        _scroll.jumpTo(position.maxScrollExtent * index / _turns!.length);
        _revealEdit(index, tries - 1);
      });

  /// Lưu xong mới đóng phần sửa. Trả về false khi chưa lưu được.
  Future<bool> _finishEdit() async {
    final edit = _edit;
    if (edit == null) return true;
    final saved = await edit.save.flush();
    if (!mounted) return false;
    if (saved && _edit == edit) {
      _closeEdit();
      // Không chờ stream, để vuốt xoá ngay vẫn hoàn tác được chữ vừa sửa.
      _showEdited(edit);
    }
    return saved;
  }

  void _closeEdit() {
    final edit = _edit!;
    _edit = null;
    // Ô nhập còn trên màn tới hết khung hình này.
    WidgetsBinding.instance.addPostFrameCallback((_) => edit.dispose());
  }

  void _setSpeaker(int turnId, Character speaker) {
    setState(() {
      _turns = [
        for (final turn in _turns!)
          turn.id == turnId
              ? turn.copyWith(characterId: () => speaker.id)
              : turn,
      ];
    });
    unawaited(_write(() => _segments.setSpeaker(turnId, speaker.id)));
  }

  /// Chiều dài danh sách là ước lượng cho đến khi vẽ tới cuối, nên cuộn lại vài
  /// khung hình.
  void _scrollToEnd([int tries = 5]) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients || tries == 0) return;
        if (_scroll.position.extentAfter <= 0) return;
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        _scrollToEnd(tries - 1);
      });

  /// Bàn phím mở làm danh sách ngắn lại: giữ lượt đang sửa, hoặc lượt cuối nếu
  /// đang ở cuối, không bị che.
  bool _onMetrics(ScrollMetricsNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return false;
    final lost = _viewport - metrics.viewportDimension;
    _viewport = metrics.viewportDimension;
    if (lost <= 0) return false;
    if (_edit case final edit?) {
      if (_editKey.currentContext case final turn?) {
        unawaited(
          Scrollable.ensureVisible(
            turn,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ),
        );
      } else {
        // Bàn phím cao đẩy lượt đang sửa ra khỏi phần được vẽ.
        _revealEdit(_turns!.indexWhere((turn) => turn.id == edit.turnId));
      }
    } else if (_lineFocus.hasFocus && metrics.extentAfter <= lost + 1) {
      _scrollToEnd();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    ref.watch(assignMissingVoicesProvider(_projectId));
    _voices = ref.watch(spokenVoicesProvider(_projectId)).value ?? const {};
    _tuning = ref.watch(lessonTuningProvider(_projectId)) ?? _tuning;
    _mustRead = rereadCheck(
      ref.watch(projectAudioProvider(_projectId)).value,
      _tuning,
    );
    watchTextPreview([...?_turns?.map(_previewOf)]);
    final characters = ref.watch(projectCharactersProvider(_projectId));
    final hasError =
        characters.hasError ||
        ref.watch(projectTurnsProvider(_projectId)).hasError;
    final failed = _status == AutosaveStatus.failed;
    final (cast, turns) = (characters.value, _turns);
    final ready = !hasError && cast != null && cast.isNotEmpty && turns != null;
    return PopScope(
      canPop: _status == AutosaveStatus.saved,
      onPopInvokedWithResult: (didPop, _) {
        didPop ? stopTextPreview() : unawaited(_leave());
      },
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: AppBackgrounds.of(context).purple),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            toolbarHeight: AppSize.editorToolbar,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.editorDialogueTitle),
                Text(
                  _status == AutosaveStatus.saved && _importing
                      ? l10n.importReading
                      : autosaveLabel(l10n, _status),
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: failed
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            actions: [
              if (failed)
                IconButton(
                  onPressed: _flush,
                  tooltip: l10n.actionRetry,
                  icon: const Icon(Icons.refresh),
                ),
              IconButton(
                onPressed: ready && !_importing ? _openVoices : null,
                tooltip: l10n.castVoicesOpen,
                icon: const Icon(Icons.mic_none_outlined),
              ),
              IconButton(
                onPressed: ready && !_importing ? _openSettings : null,
                tooltip: l10n.lessonSettingsTitle,
                icon: const Icon(Icons.settings_outlined),
              ),
              PopupMenuButton<void>(
                tooltip: l10n.editorMenu,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    enabled: ready && !_importing,
                    onTap: _import,
                    child: Text(l10n.importSpreadsheet),
                  ),
                  PopupMenuItem(
                    enabled: !ref.read(dialogueTemplateProvider),
                    onTap: () => shareDialogueTemplate(context, ref),
                    child: Text(l10n.templateDownload),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _onMetrics,
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.xxs,
                      AppSpacing.screen,
                      AppSpacing.sm,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: TitleField(
                        widget.project,
                        isNew: widget.isNew,
                        autofocus: widget.isNew,
                      ),
                    ),
                  ),
                  if (hasError)
                    SliverToBoxAdapter(child: _error(l10n))
                  else if (ready) ...[
                    SliverToBoxAdapter(
                      child: CharacterStrip(
                        projectId: _projectId,
                        characters: cast,
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen,
                        vertical: AppSpacing.sm,
                      ),
                      sliver: SliverToBoxAdapter(child: _info(l10n, turns)),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen,
                      ),
                      sliver: turns.isEmpty
                          ? SliverToBoxAdapter(
                              child: Text(
                                l10n.dialogueEmpty,
                                style: theme.textTheme.bodyMedium!.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            )
                          : _list(cast, turns),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Đặt ở đây để thông báo Hoàn tác nổi phía trên, không che ô nhập.
          bottomNavigationBar: ready ? _composer(l10n, cast, turns) : null,
        ),
      ),
    );
  }

  Widget _error(AppLocalizations l10n) => EmptyState(
    icon: Icons.error_outline,
    title: l10n.editorErrorTitle,
    message: l10n.libraryErrorMessage,
    action: AppButton(
      label: l10n.actionRetry,
      onPressed: () => ref
        ..invalidate(projectCharactersProvider(_projectId))
        ..invalidate(projectTurnsProvider(_projectId)),
    ),
  );

  Widget _info(AppLocalizations l10n, List<Segment> turns) {
    final characterCount =
        ref.watch(projectCharactersProvider(_projectId)).value?.length ?? 0;
    final wordCount = turns.fold(0, (sum, t) => sum + _sizeOf(t).words);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            EditorStats(
              countLabel: l10n.dialogueTurnCount(turns.length),
              wordCount: wordCount,
              duration: estimateDuration(
                [
                  for (final turn in turns)
                    (_sizeOf(turn), _tuning.speedOf(turn.characterId)),
                ],
                _tuning.settings,
                characterCount: characterCount,
              ),
              audioStatus: ref.watch(projectAudioStatusProvider(_projectId)),
            ),
            CreateAudioButton(
              isEmpty: !turns.any(_canHear),
              wordCount: wordCount,
              tagProblems: _tagProblems.values.fold(0, (sum, n) => sum + n),
              onShowTagProblem: _showTagProblem,
              onCreate: _create,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.small,
            ),
          ],
        ),
        if (wordCount > maxPassageWords)
          WarningBox(tooLongMessage(l10n, wordCount)),
      ],
    );
  }

  /// Các lượt đang được đo ở isolate khác.
  final _measuring = <int>{};

  Future<void> _measureLater(Segment turn, TagOptions tags) async {
    if (!_measuring.add(turn.id)) return;
    final size = await measureLater(turn.content, tags);
    _measuring.remove(turn.id);
    if (!mounted || !_sizes.containsKey(turn.id)) return;
    setState(() => _sizes[turn.id] = (turn.content, tags, size));
  }

  /// Lượt có gì để nghe không, theo chữ đang gõ nếu lượt đang được sửa.
  bool _canHear(Segment turn) =>
      isReadable(_edit?.turnId == turn.id ? _edit!.content : turn.content);

  /// Chỉ đo lại lượt vừa đổi chữ, hoặc cả bài khi đổi cách đọc tag.
  TextSize _sizeOf(Segment turn) {
    final tags = _tuning.settings.tags;
    if (_sizes[turn.id] case (final text, final known, final size)
        when text == turn.content && known == tags) {
      return size;
    }
    // Lượt rất dài thì tạm hiện số cũ và đo ở isolate khác.
    if (turn.content.length > maxInstantLength) {
      if (_sizes[turn.id] case (_, _, final old)) {
        unawaited(_measureLater(turn, tags));
        return old;
      }
    }
    final size = measureText(turn.content, tags: tags);
    _sizes[turn.id] = (turn.content, tags, size);
    return size;
  }

  Widget _list(List<Character> cast, List<Segment> turns) =>
      SliverReorderableList(
        itemCount: turns.length,
        onReorderItem: _move,
        proxyDecorator: (child, _, _) =>
            Material(type: MaterialType.transparency, child: child),
        itemBuilder: (_, i) {
          final turn = turns[i];
          final speaker = cast
              .where((c) => c.id == turn.characterId)
              .firstOrNull;
          // Vừa xoá nhân vật: danh sách nhân vật tới trước danh sách lượt.
          if (speaker == null) return SizedBox.shrink(key: ValueKey(turn.id));
          final editing = _edit?.turnId == turn.id;
          return _Turn(
            key: ValueKey((turn.id, _failures)),
            turn: turn,
            index: i,
            speaker: speaker,
            alignRight: isOnRight(speaker, cast),
            isStale: _mustRead(turn),
            duration: estimateLine(
              _sizeOf(turn),
              _tuning.speedOf(turn.characterId),
              _tuning.settings,
            ),
            bubbleKey: editing ? _editKey : null,
            preview: _previewOf(turn),
            onPlay: _canHear(turn) ? () => _play(turn) : null,
            onEdit: () => _startEdit(turn.id),
            onDelete: () => _delete(turn),
          );
        },
      );

  Widget _composer(
    AppLocalizations l10n,
    List<Character> cast,
    List<Segment> turns,
  ) {
    final edit = _edit;
    final index = turns.indexWhere((t) => t.id == edit?.turnId);
    if (edit != null && index >= 0) {
      return DialogueComposer(
        key: ObjectKey(edit),
        label: l10n.dialogueEditTurn(index + 1),
        characters: cast,
        speaker: cast.firstWhere(
          (c) => c.id == turns[index].characterId,
          orElse: () => cast.first,
        ),
        onSpeakerChanged: (speaker) => _setSpeaker(edit.turnId, speaker),
        controller: edit.line,
        focusNode: edit.focus,
        autofocus: true,
        submitIcon: Icons.check,
        submitLabel: l10n.dialogueEditDone,
        onSubmit: _finishEdit,
        onFixReading: (word) => _fixReading(word, turns[index].characterId),
        emptyError: l10n.dialogueLineEmpty,
      );
    }
    final speaker = _draftSpeaker(cast);
    return DialogueComposer(
      key: const ValueKey('draft'),
      label: l10n.dialogueNextTurn,
      characters: cast,
      speaker: speaker,
      onSpeakerChanged: (speaker) {
        setState(() => _speakerId = speaker.id);
        _onDraftChanged();
      },
      controller: _line,
      focusNode: _lineFocus,
      submitIcon: Icons.add,
      submitLabel: l10n.dialogueAdd,
      onSubmit: () => _adding = _add(speaker),
      onFixReading: (word) => _fixReading(word, speaker.id),
    );
  }
}

/// Một lần sửa chữ của lượt đã có, tự lưu trong lúc gõ.
class _TurnEdit {
  _TurnEdit(Segment turn, Future<bool> Function(String content) save)
    : turnId = turn.id,
      _original = turn.content,
      line = TagTextController(text: turn.content),
      save = Autosave(saved: turn.content, save: save) {
    line.addListener(() => this.save.change(content));
  }

  final int turnId;
  final String _original;
  final TextEditingController line;
  final FocusNode focus = FocusNode();
  final Autosave<String> save;

  /// Chữ sẽ được lưu. Xoá trống thì trả lại chữ lúc bắt đầu sửa, vì không có
  /// lượt thoại rỗng.
  String get content {
    final text = line.text.trim();
    return text.isEmpty || line.text == _original ? _original : text;
  }

  void dispose() {
    save.dispose();
    line.dispose();
    focus.dispose();
  }
}

/// Một dòng của danh sách: bong bóng, nút nghe và tay cầm ≡ ở phía đối diện. Chạm để sửa,
/// vuốt trái để xoá.
class _Turn extends ConsumerWidget {
  const _Turn({
    required this.turn,
    required this.index,
    required this.speaker,
    required this.alignRight,
    required this.isStale,
    required this.duration,
    required this.bubbleKey,
    required this.preview,
    required this.onPlay,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final Segment turn;
  final int index;
  final Character speaker;
  final bool alignRight;
  final bool isStale;
  final Duration duration;

  /// Khác null khi lượt đang được sửa.
  final Key? bubbleKey;
  final PreviewText preview;

  /// Null khi lượt không có gì để đọc, như lượt chỉ có `[pause N]`.
  final VoidCallback? onPlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final playback = watchPlayback(ref, preview);
    const gap = EdgeInsets.only(bottom: AppSpacing.sm);
    const shortest = Duration(seconds: 1);
    final handle = ReorderableDragStartListener(
      index: index,
      child: SizedBox.square(
        dimension: AppSize.iconTile,
        child: Icon(
          Icons.reorder,
          color: scheme.onSurfaceVariant,
          semanticLabel: l10n.dialogueMove(index + 1),
        ),
      ),
    );
    final bubble = MergeSemantics(
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: l10n.dialogueDelete): onDelete,
        },
        child: DialogueBubble(
          key: bubbleKey,
          characterName: speaker.name,
          colorIndex: speaker.colorIndex,
          number: index + 1,
          text: turn.content,
          duration: l10n.editorDuration(
            minutesSeconds(duration < shortest ? shortest : duration),
          ),
          alignRight: alignRight,
          isStale: isStale,
          isPlaying: playback == VoicePlayback.playing,
          selected: bubbleKey != null,
          onTap: onEdit,
        ),
      ),
    );
    final play = switch (onPlay) {
      null => null,
      final onPlay => TextPreviewButton(
        playback: playback,
        playLabel: l10n.previewPlayTurn(index + 1),
        stopLabel: l10n.previewStopTurn(index + 1),
        onPressed: onPlay,
      ),
    };
    return Dismissible(
      key: ValueKey(turn.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Padding(
        padding: gap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
            ),
          ),
        ),
      ),
      child: Padding(
        padding: gap,
        child: Row(
          children: [
            if (alignRight) handle,
            Expanded(
              child: Row(
                mainAxisAlignment: alignRight
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: AppSpacing.xxs,
                children: [
                  if (alignRight) ?play,
                  Flexible(child: bubble),
                  if (!alignRight) ?play,
                ],
              ),
            ),
            if (!alignRight) handle,
          ],
        ),
      ),
    );
  }
}
