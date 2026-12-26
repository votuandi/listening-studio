import 'package:audio_mix/audio_mix.dart' show LessonPart;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/tts/voice_assignment.dart' show firstSentence;
import '../../domain/exam_settings.dart';
import '../../domain/lesson_settings.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_text_field.dart';
import '../../ui/tag_text.dart';
import '../../ui/warning_box.dart';
import '../voices/voice_tile.dart';
import 'project_voices.dart';
import 'settings_controls.dart';
import 'tag_editing.dart';
import 'voice_picker_sheet.dart';

/// Nhóm "Cấu trúc bài thi": beep, câu dẫn, thời gian đọc câu hỏi, số lần phát.
class ExamSettingsCard extends ConsumerStatefulWidget {
  const ExamSettingsCard(
    this.voices, {
    required this.tuning,
    required this.onChanged,
    this.showProblem = false,
    super.key,
  });

  final ProjectVoices voices;
  final LessonTuning tuning;
  final ValueChanged<ExamSettings> onChanged;

  /// Đặt con trỏ vào câu dẫn đầu tiên có tag sai.
  final bool showProblem;

  @override
  ConsumerState<ExamSettingsCard> createState() => _ExamSettingsCardState();
}

class _ExamSettingsCardState extends ConsumerState<ExamSettingsCard> {
  /// Cấu trúc lúc bắt đầu kéo thời gian. Mỗi nấc tính lại từ đây, để số giây kéo
  /// ngang qua không bị nhầm với số khác có sẵn trong câu.
  ExamSettings? _beforeDrag;

  @override
  Widget build(BuildContext context) {
    final ExamSettingsCard(:voices, :tuning, :onChanged, :showProblem) = widget;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final exam = tuning.settings.exam;
    final spoken = exam.announcements(voices.characterCount);
    final wrong = !showProblem
        ? null
        : spoken.entries
              .where((entry) => countTagProblems(entry.value) > 0)
              .firstOrNull
              ?.key;
    Widget field(LessonPart part, String label) => _AnnouncementField(
      key: ValueKey(part),
      label: label,
      edited: exam.texts[part],
      template: exam.template(part, voices.characterCount),
      showProblem: part == wrong,
      onChanged: (text) => onChanged(exam.withText(part, text)),
    );
    return SettingsCard(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.audioStale,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Icon(Icons.repeat, color: colors.onAudioStale),
            ),
          ),
          title: Text(l10n.examTitle, style: theme.textTheme.labelLarge),
          subtitle: Text(l10n.examHint),
          value: exam.enabled,
          onChanged: (value) => onChanged(exam.copyWith(enabled: value)),
        ),
        if (exam.enabled) ...[
          _Plays(
            exam.plays,
            onChanged: (plays) => onChanged(exam.copyWith(plays: plays)),
          ),
          LabeledSlider(
            label: l10n.examQuestionTime,
            value: exam.questionSeconds,
            min: 0,
            max: maxQuestionSeconds,
            step: questionSecondsStep,
            color: scheme.primary,
            textColor: scheme.primary,
            format: l10n.examQuestionTimeValue,
            onChangeStart: () => _beforeDrag = exam,
            onChanged: (seconds) => onChanged(
              (_beforeDrag ?? exam).copyWith(questionSeconds: seconds),
            ),
            onChangeEnd: () => _beforeDrag = null,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.examBeep),
            value: exam.beep,
            onChanged: (value) => onChanged(exam.copyWith(beep: value)),
          ),
          field(LessonPart.intro, l10n.examIntro),
          // Không có thời gian hay không nghe lại thì cũng không có câu báo.
          if (exam.questionSeconds > 0)
            field(LessonPart.question, l10n.examQuestion),
          if (exam.hasUnclearSeconds)
            WarningBox(l10n.examUnclearSeconds(exam.questionSeconds)),
          if (exam.plays > 1) field(LessonPart.again, l10n.examAgain),
          if (spoken.isNotEmpty) _voice(context, spoken.values),
        ],
      ],
    );
  }

  Widget _voice(BuildContext context, Iterable<String> texts) {
    final l10n = AppLocalizations.of(context);
    final ExamSettingsCard(:voices, :tuning, :onChanged) = widget;
    final settings = tuning.settings;
    final voice = voices.announcer(settings.exam.voiceId);
    final hasPack = ref.watch(activeVoicePackProvider) != null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.examVoice),
      subtitle: Text('${voice.name} · ${voice.detail(l10n)}'),
      trailing: const Icon(Icons.chevron_right),
      enabled: hasPack,
      onTap: () async {
        final chosen = await showVoicePicker(
          context,
          voices.project.id,
          Reader(
            characterId: null,
            name: l10n.announcer,
            colorIndex: 0,
            assigned: voice,
            spoken: voice,
            speed: settings.speed,
            firstLine: firstSentence(texts),
            isStale: false,
          ),
          isAnnouncer: true,
        );
        if (chosen == null || !context.mounted) return;
        onChanged(settings.exam.copyWith(voiceId: chosen.id));
      },
    );
  }
}

/// Số lần phát, chỉnh từng lần một.
class _Plays extends StatelessWidget {
  const _Plays(this.plays, {required this.onChanged});

  final int plays;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Chữ to thì bộ đếm xuống dòng dưới.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xs,
      children: [
        Text(l10n.examPlays, style: theme.textTheme.labelMedium),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            IconButton.outlined(
              onPressed: plays > minPlays ? () => onChanged(plays - 1) : null,
              tooltip: l10n.examPlaysLess,
              icon: const Icon(Icons.remove),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.examPlaysValue(plays),
                style: theme.textTheme.labelLarge,
              ),
            ),
            IconButton.filled(
              onPressed: plays < maxPlays ? () => onChanged(plays + 1) : null,
              tooltip: l10n.examPlaysMore,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}

/// Ô sửa một câu dẫn. Chưa sửa thì luôn hiện câu mẫu mới nhất, ví dụ khi số giây
/// đổi.
class _AnnouncementField extends StatefulWidget {
  const _AnnouncementField({
    required this.label,
    required this.edited,
    required this.template,
    required this.showProblem,
    required this.onChanged,
    super.key,
  });

  final String label;

  /// Chữ giáo viên đã sửa, null khi đang dùng [template].
  final String? edited;
  final String template;
  final bool showProblem;

  /// Null là dùng lại câu mẫu.
  final ValueChanged<String?> onChanged;

  @override
  State<_AnnouncementField> createState() => _AnnouncementFieldState();
}

class _AnnouncementFieldState extends State<_AnnouncementField> {
  late final _controller = TagTextController(
    text: widget.edited ?? widget.template,
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.showProblem) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showTagProblem(_controller, _focus);
      });
    }
  }

  @override
  void didUpdateWidget(_AnnouncementField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final text = widget.edited ?? widget.template;
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final problem = parseTags(_controller.text)
        .where((tag) => tag.problem != null)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: widget.label,
          controller: _controller,
          focusNode: _focus,
          maxLines: null,
          textInputAction: TextInputAction.done,
          helper: l10n.examEmptyHint,
          error: problem == null ? null : tagProblemMessage(l10n, problem),
          onChanged: (text) =>
              widget.onChanged(text == widget.template ? null : text),
        ),
        if (widget.edited != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => widget.onChanged(null),
              child: Text(l10n.examUseTemplate),
            ),
          ),
      ],
    );
  }
}
