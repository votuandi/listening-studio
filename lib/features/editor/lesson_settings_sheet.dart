import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' show TagOptions;

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../data/providers.dart';
import '../../domain/lesson_settings.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../../domain/reading_time.dart';
import '../../domain/segment.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_filter_chip.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_toast.dart';
import '../../ui/character_avatar.dart';
import '../../ui/warning_box.dart';
import '../library/library_labels.dart';
import '../settings/lesson_defaults.dart';
import 'autosave.dart';
import 'dialogue_controller.dart';
import 'project_voices.dart';

/// Mở bảng "Cài đặt bài nghe". Đổi gì cũng tự lưu, nên đóng bảng cách nào cũng
/// không mất; xong khi đã đóng và lưu.
Future<void> showLessonSettingsSheet(
  BuildContext context,
  int projectId,
) async {
  final l10n = AppLocalizations.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final voices = await loadProjectVoices(container, projectId);
  // Đọc thẳng từ máy: stream của bài có thể chưa kịp có chữ vừa lưu.
  final turns = await container
      .read(segmentRepositoryProvider)
      .getByProject(projectId)
      .then<List<Segment>?>((turns) => turns, onError: (Object _) => null);
  if (!context.mounted) return;
  if (voices == null || turns == null) {
    return showAppToast(context, l10n.libraryErrorMessage);
  }
  // Bấm hai lần trong lúc chờ thì chỉ mở một bảng.
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

  final projects = container.read(projectRepositoryProvider);
  // Kéo thanh trượt không được đo lại chữ; chỉ đổi cách đọc tag mới phải đo.
  final sizes = <TagOptions, List<(int?, TextSize)>>{};
  List<(int?, TextSize)> sizesFor(TagOptions tags) => sizes[tags] ??= [
    for (final turn in turns)
      (turn.characterId, measureText(turn.content, tags: tags)),
  ];
  String duration(LessonTuning tuning) => l10n.lessonSettingsDuration(
    minutesSeconds(
      estimateDuration([
        for (final (characterId, size) in sizesFor(tuning.settings.tags))
          (size, tuning.speedOf(characterId)),
      ], tuning.settings),
    ),
  );
  final subtitle = ValueNotifier(duration(voices.tuning));
  final autosave = Autosave<LessonTuning>(
    saved: voices.tuning,
    save: (tuning) => projects.saveTuning(projectId, tuning),
  );
  await showAppSheet<void>(
    context,
    title: l10n.lessonSettingsTitle,
    liveSubtitle: subtitle,
    builder: (_) => _LessonSettings(
      voices,
      autosave: autosave,
      onChanged: (tuning) {
        subtitle.value = duration(tuning);
        autosave.change(tuning);
      },
    ),
  );
  final isSaved = await autosave.flush();
  autosave.dispose();
  if (!isSaved && context.mounted) {
    showAppToast(context, l10n.lessonSettingsNotSaved);
  }
}

/// 1500 thành "1.5".
String _secondsText(int milliseconds) =>
    (milliseconds / Duration.millisecondsPerSecond).toStringAsFixed(1);

class _LessonSettings extends ConsumerStatefulWidget {
  const _LessonSettings(
    this.voices, {
    required this.autosave,
    required this.onChanged,
  });

  /// Bài lúc mở bảng.
  final ProjectVoices voices;
  final Autosave<LessonTuning> autosave;
  final ValueChanged<LessonTuning> onChanged;

  @override
  ConsumerState<_LessonSettings> createState() => _LessonSettingsState();
}

class _LessonSettingsState extends ConsumerState<_LessonSettings> {
  late LessonTuning _tuning = widget.voices.tuning;
  late final AppLifecycleListener _lifecycle;
  bool _defaultFailed = false;

  @override
  void initState() {
    super.initState();
    widget.autosave.addListener(_showSaving);
    // Hệ điều hành có thể dừng app bất cứ lúc nào sau khi rời màn hình.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) {
          unawaited(widget.autosave.flush());
        }
      },
    );
  }

  @override
  void dispose() {
    widget.autosave.removeListener(_showSaving);
    _lifecycle.dispose();
    super.dispose();
  }

  void _showSaving() => setState(() {});

  void _change(LessonTuning tuning) {
    if (tuning == _tuning) return;
    setState(() => _tuning = tuning);
    widget.onChanged(tuning);
  }

  void _changeSettings(LessonSettings settings) =>
      _change(_tuning.withSettings(settings));

  Future<void> _setDefault() async {
    var failed = false;
    try {
      await ref
          .read(appSettingsRepositoryProvider)
          .saveLessonDefaults(_tuning.settings);
    } on Exception {
      failed = true;
    }
    if (mounted) setState(() => _defaultFailed = failed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ProjectVoices(:project, :readers) = widget.voices;
    final settings = _tuning.settings;
    final isPassage = project.type == ProjectType.passage;
    final isDefault = ref.watch(lessonDefaultsProvider).value == settings;
    final status = lessonAudioStatus(
      ref.watch(projectAudioProvider(project.id)).value,
      ref.watch(projectTurnsProvider(project.id)).value ?? const [],
      _tuning,
      ref.watch(activeVoicePackProvider),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        if (widget.autosave.status == AutosaveStatus.failed)
          WarningBox(l10n.lessonSettingsNotSaved),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xxs,
          children: [
            for (final preset in LessonPreset.values)
              AppFilterChip(
                label: switch (preset) {
                  LessonPreset.a2 => l10n.lessonPresetA2,
                  LessonPreset.b1 => l10n.lessonPresetB1,
                  LessonPreset.b2 => l10n.lessonPresetB2,
                },
                selected: preset.applyTo(settings) == settings,
                color: scheme.primary,
                onColor: scheme.onPrimary,
                onSelected: () => _changeSettings(preset.applyTo(settings)),
              ),
          ],
        ),
        if (status != AudioStatus.notCreated) _AudioNote(status),
        _LabeledSlider(
          label: l10n.lessonSpeed,
          value: settings.speed,
          min: minSpeed,
          max: maxSpeed,
          step: speedStep,
          color: scheme.primary,
          textColor: scheme.primary,
          format: (speed) => l10n.lessonSpeedValue(speedText(speed)),
          onChanged: (speed) =>
              _changeSettings(settings.copyWith(speed: speed)),
        ),
        _pause(
          label: l10n.lessonSentencePause,
          value: settings.sentencePauseMs,
          max: maxSentencePauseMs,
          color: scheme.secondary,
          textColor: scheme.onSecondaryContainer,
          onChanged: (ms) =>
              _changeSettings(settings.copyWith(sentencePauseMs: ms)),
        ),
        _pause(
          label: isPassage ? l10n.lessonParagraphPause : l10n.lessonTurnPause,
          value: settings.turnPauseMs,
          max: maxTurnPauseMs,
          color: scheme.tertiary,
          textColor: scheme.onTertiaryContainer,
          onChanged: (ms) =>
              _changeSettings(settings.copyWith(turnPauseMs: ms)),
        ),
        _pause(
          label: l10n.lessonEdgePause,
          value: settings.edgePauseMs,
          max: maxEdgePauseMs,
          color: scheme.tertiary,
          textColor: scheme.onTertiaryContainer,
          onChanged: (ms) =>
              _changeSettings(settings.copyWith(edgePauseMs: ms)),
        ),
        if (!isPassage) _characters(l10n, readers),
        _tags(l10n),
        if (_defaultFailed) WarningBox(l10n.lessonDefaultNotSaved),
        AppButton(
          label: isDefault ? l10n.lessonIsDefault : l10n.lessonSetDefault,
          icon: isDefault ? Icons.check : null,
          variant: AppButtonVariant.outline,
          onPressed: isDefault ? null : _setDefault,
        ),
        AppButton(
          label: l10n.lessonSettingsApply,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _pause({
    required String label,
    required int value,
    required int max,
    required Color color,
    required Color textColor,
    required ValueChanged<int> onChanged,
  }) {
    final l10n = AppLocalizations.of(context);
    return _LabeledSlider(
      label: label,
      value: value,
      min: 0,
      max: max,
      step: pauseStepMs,
      color: color,
      textColor: textColor,
      format: (ms) => l10n.lessonPauseValue(_secondsText(ms)),
      semanticFormat: (ms) => l10n.lessonPauseLabel(_secondsText(ms)),
      onChanged: onChanged,
    );
  }

  Widget _characters(AppLocalizations l10n, List<Reader> readers) {
    final theme = Theme.of(context);
    return _SettingsCard(
      title: l10n.lessonCharacterSpeeds,
      children: [
        Text(
          l10n.lessonCharacterSpeedsHint,
          style: theme.textTheme.bodySmall!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        for (final Reader(:characterId, :name, :colorIndex) in readers)
          _CharacterSpeed(
            name: name!,
            colorIndex: colorIndex,
            speed: _tuning.speedOf(characterId),
            settings: _tuning.settings,
            onChanged: (speed) =>
                _change(_tuning.withSpeed(characterId!, speed)),
          ),
      ],
    );
  }

  Widget _tags(AppLocalizations l10n) {
    final settings = _tuning.settings;
    final TagOptions(:doubleLetters, :doubleDigits, :zeroAsOh) = settings.tags;
    void change({bool? letters, bool? digits, bool? zero}) => _changeSettings(
      settings.copyWith(
        tags: TagOptions(
          doubleLetters: letters ?? doubleLetters,
          doubleDigits: digits ?? doubleDigits,
          zeroAsOh: zero ?? zeroAsOh,
        ),
      ),
    );
    Widget option(
      String title,
      String hint, {
      required bool value,
      required ValueChanged<bool> onChanged,
    }) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(hint),
      value: value,
      onChanged: onChanged,
    );
    return _SettingsCard(
      title: l10n.lessonTags,
      children: [
        option(
          l10n.lessonDoubleLetters,
          l10n.lessonDoubleLettersHint,
          value: doubleLetters,
          onChanged: (value) => change(letters: value),
        ),
        option(
          l10n.lessonDoubleDigits,
          zeroAsOh
              ? l10n.lessonDoubleDigitsHint
              : l10n.lessonDoubleDigitsZeroHint,
          value: doubleDigits,
          onChanged: (value) => change(digits: value),
        ),
        option(
          l10n.lessonZeroAsOh,
          l10n.lessonZeroAsOhHint,
          value: zeroAsOh,
          onChanged: (value) => change(zero: value),
        ),
      ],
    );
  }
}

/// Một nhóm tuỳ chỉnh có tiêu đề.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: AppColors.of(context).cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.xs,
          children: [
            Text(title, style: theme.textTheme.labelLarge),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Âm thanh đã tạo còn dùng được không, và phải làm gì.
class _AudioNote extends StatelessWidget {
  const _AudioNote(this.status);

  final AudioStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final (icon, label, color) = switch (status) {
      AudioStatus.stale => (
        Icons.refresh,
        l10n.lessonAudioStale,
        colors.onAudioStale,
      ),
      AudioStatus.needsMix => (
        Icons.bolt_outlined,
        l10n.lessonAudioNeedsMix,
        colors.onAudioStale,
      ),
      AudioStatus.ready || AudioStatus.notCreated => (
        Icons.check,
        l10n.lessonAudioReady,
        colors.onAudioReady,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          Icon(icon, size: 16, color: color),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall!
                  .copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Thanh trượt có tên, giá trị đang chọn và hai đầu mút.
class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.color,
    required this.textColor,
    required this.format,
    required this.onChanged,
    this.semanticFormat,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final Color color;
  final Color textColor;
  final String Function(int value) format;

  /// Cách đọc giá trị cho trình đọc màn hình, mặc định như [format].
  final String Function(int value)? semanticFormat;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ends = theme.textTheme.labelSmall!.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Tính lại theo nấc để không giữ phần lẻ của vị trí ngón tay.
    // 0.70x thành 0.7x, 2.0 s thành 2 s.
    String short(int value) =>
        format(value).replaceFirst(RegExp(r'\.?0+(?=\D*$)'), '');
    int snap(double value) => (value / step).round() * step;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            spacing: AppSpacing.xs,
            children: [
              Expanded(child: Text(label, style: theme.textTheme.labelMedium)),
              Text(
                format(value),
                style: theme.textTheme.labelLarge!.copyWith(color: textColor),
              ),
            ],
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: label,
            child: Slider(
              value: value.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: (max - min) ~/ step,
              activeColor: color,
              semanticFormatterCallback: (value) =>
                  (semanticFormat ?? format)(snap(value)),
              onChanged: (value) => onChanged(snap(value)),
            ),
          ),
        ),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(short(min), style: ends),
              Text(short(max), style: ends),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tốc độ của một nhân vật, chỉnh từng nấc quanh tốc độ chung.
class _CharacterSpeed extends StatelessWidget {
  const _CharacterSpeed({
    required this.name,
    required this.colorIndex,
    required this.speed,
    required this.settings,
    required this.onChanged,
  });

  final String name;
  final int colorIndex;
  final int speed;
  final LessonSettings settings;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final offset = speed - settings.speed;
    final difference = speedText(offset.abs());
    final person = Row(
      spacing: AppSpacing.sm,
      children: [
        CharacterAvatar(name: name, colorIndex: colorIndex),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.labelMedium),
              Text(
                offset == 0
                    ? l10n.lessonSpeedCommon
                    : offset < 0
                    ? l10n.lessonSpeedSlower(difference)
                    : l10n.lessonSpeedFaster(difference),
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        IconButton.outlined(
          onPressed: speed > settings.slowest
              ? () => onChanged(speed - speedStep)
              : null,
          tooltip: l10n.lessonSlowDown(name),
          icon: const Icon(Icons.remove),
        ),
        Text(
          l10n.lessonSpeedValue(speedText(speed)),
          style: theme.textTheme.labelLarge,
        ),
        IconButton.filled(
          onPressed: speed < settings.fastest
              ? () => onChanged(speed + speedStep)
              : null,
          tooltip: l10n.lessonSpeedUp(name),
          icon: const Icon(Icons.add),
        ),
      ],
    );
    // Màn hẹp hoặc chữ to thì hai nút xuống dòng dưới.
    final width = MediaQuery.textScalerOf(context).scale(290);
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < width
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [person, buttons],
            )
          : Row(
              spacing: AppSpacing.xs,
              children: [
                Expanded(child: person),
                buttons,
              ],
            ),
    );
  }
}
