import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../data/repositories/voice_repository.dart';
import '../../domain/project.dart';
import '../../domain/voice_pack.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_toast.dart';
import '../../ui/character_avatar.dart';
import '../../ui/stale_mark.dart';
import '../../ui/warning_box.dart';
import '../voice_packs/voice_pack_banner.dart';
import '../voice_packs/voice_pack_labels.dart';
import '../voices/voice_preview.dart';
import '../voices/voice_tile.dart';
import 'project_voices.dart';
import 'voice_picker_sheet.dart';

/// Mở bảng gán giọng: vùng giọng của cả bài và giọng của từng nhân vật, hoặc
/// của người đọc với đoạn văn.
Future<void> showCastVoicesSheet(BuildContext context, int projectId) async {
  final l10n = AppLocalizations.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final ProjectVoices voices;
  // Vừa mở bài đã bấm thì dữ liệu còn đang đọc.
  final ready = Completer<ProjectVoices>();
  final subscription = container.listen(projectVoicesProvider(projectId), (
    _,
    voices,
  ) {
    if (ready.isCompleted) return;
    if (voices case AsyncData(:final value)) ready.complete(value);
    if (voices case AsyncError(:final error)) ready.completeError(error);
  }, fireImmediately: true);
  try {
    voices = await ready.future.timeout(const Duration(seconds: 5));
  } on Object {
    if (context.mounted) showAppToast(context, l10n.libraryErrorMessage);
    return;
  } finally {
    subscription.close();
  }
  // Bấm hai lần trong lúc chờ thì chỉ mở một bảng.
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
  final Project(:title, :type) = voices.project;
  final isPassage = type == ProjectType.passage;
  await showAppSheet<void>(
    context,
    title: isPassage ? l10n.voicesTitle : l10n.castVoicesTitle,
    subtitle: isPassage
        ? title
        : l10n.castVoicesSubtitle(title, voices.readers.length),
    builder: (_) => _CastVoices(projectId),
  );
  stopVoicePreview(container);
}

class _CastVoices extends ConsumerStatefulWidget {
  const _CastVoices(this.projectId);

  final int projectId;

  @override
  ConsumerState<_CastVoices> createState() => _CastVoicesState();
}

class _CastVoicesState extends ConsumerState<_CastVoices> with VoicePreviewing {
  String? _message;

  @override
  void showPreviewMessage(String message) => setState(() => _message = message);

  Future<void> _save(
    Future<bool> Function(VoiceRepository repository) change,
  ) async {
    setState(() => _message = null);
    var saved = false;
    try {
      saved = await change(ref.read(voiceRepositoryProvider));
    } on Exception {
      // Báo ở dưới, chung với trường hợp nhân vật không còn.
    }
    if (saved || !mounted) return;
    setState(() => _message = AppLocalizations.of(context).characterNotSaved);
  }

  Future<void> _pick(Reader reader) async {
    stopVoicePreview(ProviderScope.containerOf(context, listen: false));
    final voice = await showVoicePicker(context, widget.projectId, reader);
    if (voice == null || !mounted) return;
    await _save(
      (repository) => repository.setVoice(
        widget.projectId,
        reader.characterId,
        voice.id,
        voice.pack,
      ),
    );
  }

  void _play(Reader reader) {
    setState(() => _message = null);
    unawaited(
      togglePreview(
        reader.spoken!.id,
        reader.firstLine ?? AppLocalizations.of(context).voicesSampleText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenForUnknownWords();
    final data = ref.watch(projectVoicesProvider(widget.projectId)).value;
    if (data == null) return Text(l10n.libraryErrorMessage);
    final ProjectVoices(:project, :pack, :readers) = data;
    final theme = Theme.of(context);
    final isPassage = project.type == ProjectType.passage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        // Tự ẩn khi đã có giọng.
        if (pack == null) const VoicePackBanner(),
        if (_message case final message?) WarningBox(message),
        Text(l10n.castVoicesAccent, style: theme.textTheme.labelMedium),
        _accents(l10n, project, pack),
        if (_accentNote(l10n, data) case final note?) _note(note),
        if (!isPassage) ...[
          const SizedBox(height: AppSpacing.xxs),
          Text(l10n.castVoicesEach, style: theme.textTheme.labelMedium),
        ],
        for (final reader in readers)
          _ReaderRow(
            reader,
            key: ValueKey(reader.characterId),
            onPick: pack == null ? null : () => _pick(reader),
            onPlay: pack == null || reader.spoken == null
                ? null
                : () => _play(reader),
          ),
        if (!isPassage) _note(l10n.castVoicesHint),
        AppButton(
          label: l10n.castVoicesDone,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _accents(AppLocalizations l10n, Project project, VoicePack? pack) {
    final accents = assignmentPack(pack).accents;
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return SegmentedButton<ProjectAccent>(
      showSelectedIcon: false,
      style: ButtonStyle(
        // Vùng đang chọn có thể bị tắt, khi gói đang dùng không có vùng đó.
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => !states.contains(WidgetState.selected)
              ? null
              : states.contains(WidgetState.disabled)
              ? colors.disabled
              : scheme.primary,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurfaceVariant
              : states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : null,
        ),
      ),
      segments: [
        for (final (accent, label) in [
          (ProjectAccent.us, l10n.voicesFilterUs),
          (ProjectAccent.uk, l10n.voicesFilterUk),
          // Một người đọc thì không có gì để trộn.
          if (project.type == ProjectType.dialogue)
            (ProjectAccent.mixed, l10n.castVoicesMixed),
        ])
          ButtonSegment(
            value: accent,
            label: Text(label),
            enabled: accent.only == null
                ? accents.length > 1
                : accents.contains(accent.only),
          ),
      ],
      selected: {project.accent},
      onSelectionChanged: (selection) => _save(
        (repository) => repository.setAccent(
          project.id,
          selection.single,
          assignmentPack(pack),
        ),
      ),
    );
  }

  /// Vì sao không chọn được vùng, hoặc vì sao có người đọc khác vùng.
  String? _accentNote(AppLocalizations l10n, ProjectVoices data) {
    final pack = data.pack;
    if (pack == null) return null;
    if (pack.accents.length == 1) {
      return l10n.castVoicesOneAccent(pack.name(l10n));
    }
    final accent = data.project.accent.only;
    if (accent == null) return null;
    final used = {for (final reader in data.readers) reader.spoken};
    bool isStuck(Reader reader) =>
        reader.spoken != null &&
        reader.spoken!.accent != accent &&
        !ttsVoices.any(
          (voice) =>
              voice.pack == pack &&
              voice.accent == accent &&
              voice.gender == reader.spoken!.gender &&
              !used.contains(voice),
        );
    return data.readers.any(isStuck)
        ? l10n.castVoicesNotEnough(pack.name(l10n), accent.label(l10n))
        : null;
  }

  Widget _note(String text) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      spacing: AppSpacing.xs,
      children: [
        Icon(Icons.info_outline, size: 16, color: color),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// Một người đọc: tên, giọng đang dùng, nút đổi giọng và nút nghe thử.
class _ReaderRow extends ConsumerWidget {
  const _ReaderRow(
    this.reader, {
    required this.onPick,
    required this.onPlay,
    super.key,
  });

  final Reader reader;
  final VoidCallback? onPick;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final Reader(:assigned, :spoken) = reader;
    final name = reader.name ?? l10n.castVoicesNarrator;
    final voiceName = spoken?.name ?? l10n.castVoicesNone;
    final playback = watchPlayback(ref, spoken?.id);
    final isIdle = playback == VoicePlayback.idle;
    final detail = theme.textTheme.bodySmall!.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final radius = BorderRadius.circular(AppRadius.card);
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: AppColors.of(context).cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPick,
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          // Chữ to hoặc tên dài thì hai nút xuống dòng dưới.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.sm,
                children: [
                  CharacterAvatar(
                    name: name,
                    colorIndex: reader.colorIndex,
                    radius: 20,
                  ),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: theme.textTheme.labelLarge),
                        if (spoken != null)
                          Text(spoken.detail(l10n), style: detail),
                        if (assigned != null && assigned != spoken)
                          Text(
                            l10n.castVoicesAssigned(
                              assigned.name,
                              assigned.pack.name(l10n),
                            ),
                            style: detail,
                          ),
                        if (reader.isStale) StaleMark(l10n.audioStatusStale),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.xs,
                children: [
                  Flexible(
                    child: Tooltip(
                      message: l10n.castVoicesChange(name),
                      child: OutlinedButton.icon(
                        onPressed: onPick,
                        iconAlignment: IconAlignment.end,
                        // Nhỏ hơn nút thường để đứng cùng dòng với tên.
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.square(AppSize.iconButton),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          textStyle: theme.textTheme.labelMedium,
                        ),
                        icon: const Icon(Icons.expand_more),
                        label: Text(voiceName),
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: onPlay,
                    tooltip: isIdle
                        ? l10n.voicesPlay(voiceName)
                        : l10n.voicesStop(voiceName),
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.secondary,
                      foregroundColor: scheme.onSecondary,
                    ),
                    icon: VoicePlaybackIcon(playback),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
