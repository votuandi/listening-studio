import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/tts/tts_voices.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_sheet.dart';
import '../../ui/warning_box.dart';
import '../voices/voice_groups.dart';
import '../voices/voice_preview.dart';
import '../voices/voice_tile.dart';
import 'project_voices.dart';

/// Cho chọn giọng khác cho [reader] của bài [projectId]. Trả về null khi đóng
/// bảng hoặc giữ nguyên giọng.
Future<TtsVoice?> showVoicePicker(
  BuildContext context,
  int projectId,
  Reader reader,
) async {
  final l10n = AppLocalizations.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final voice = await showAppSheet<TtsVoice>(
    context,
    title: l10n.voicePickerTitle(reader.name ?? l10n.castVoicesNarrator),
    subtitle: switch (reader) {
      Reader(firstLine: null) => l10n.voicePickerSample,
      Reader(:final name?) => l10n.voicePickerFirstLine(name),
      _ => l10n.voicePickerPassageLine,
    },
    scrolls: false,
    builder: (_) => _VoicePicker(projectId, reader.characterId),
  );
  stopVoicePreview(container);
  return voice;
}

class _VoicePicker extends ConsumerStatefulWidget {
  const _VoicePicker(this.projectId, this.characterId);

  final int projectId;
  final int? characterId;

  @override
  ConsumerState<_VoicePicker> createState() => _VoicePickerState();
}

class _VoicePickerState extends ConsumerState<_VoicePicker>
    with VoicePreviewing {
  VoiceFilter _filter = const VoiceFilter();
  TtsVoice? _chosen;
  String? _message;

  @override
  void showPreviewMessage(String message) => setState(() => _message = message);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenForUnknownWords();
    final data = ref.watch(projectVoicesProvider(widget.projectId)).value;
    final reader = data?.readers
        .where((reader) => reader.characterId == widget.characterId)
        .firstOrNull;
    final pack = data?.pack;
    // Nhân vật vừa bị xoá, hoặc gói cuối cùng vừa bị xoá.
    if (data == null || reader == null || pack == null) {
      return Text(l10n.voicesEmptyMessage);
    }
    final current = reader.spoken;
    // Đổi gói khi đang chọn thì giọng vừa chọn không còn trong danh sách.
    final selected = _chosen?.pack == pack ? _chosen : current;
    final groups = [
      for (final gender in _startingWith(VoiceGender.values, current?.gender))
        for (final accent in _startingWith(Accent.values, current?.accent))
          (
            l10n.voicesVoiceDetail(gender.label(l10n), accent.label(l10n)),
            [
              for (final voice in ttsVoices)
                if (voice.pack == pack &&
                    voice.gender == gender &&
                    voice.accent == accent)
                  voice,
            ],
          ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (_message case final message?) WarningBox(message),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoiceFilters(
                  _filter,
                  onChanged: (filter) => setState(() => _filter = filter),
                ),
                VoiceGroups(
                  voices: [for (final (_, voices) in groups) ...voices],
                  groups: groups,
                  filter: _filter,
                  selected: selected,
                  onSelect: (voice) => setState(() => _chosen = voice),
                  takenBy: {
                    for (final other in data.readers)
                      if (other.characterId != reader.characterId)
                        ?other.spoken: other.name ?? '',
                  },
                  onPlay: (voice) {
                    setState(() => _message = null);
                    unawaited(
                      togglePreview(
                        voice.id,
                        reader.firstLine ?? l10n.voicesSampleText,
                        speed: reader.speed,
                        tags: data.tuning.settings.tags,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        if (selected != null)
          AppButton(
            label: l10n.voicePickerChoose(selected.name),
            icon: Icons.check,
            onPressed: () =>
                Navigator.of(context)
                    .pop(selected == current ? null : selected),
          ),
      ],
    );
  }
}

List<T> _startingWith<T>(List<T> values, T? first) => [
  ?first,
  for (final value in values)
    if (value != first) value,
];
