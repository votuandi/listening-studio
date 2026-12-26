import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_filter_chip.dart';
import 'voice_list_controller.dart';
import 'voice_preview.dart';
import 'voice_tile.dart';

/// Chip lọc giọng theo vùng và giới tính.
class VoiceFilters extends StatelessWidget {
  const VoiceFilters(this.filter, {required this.onChanged, super.key});

  final VoiceFilter filter;
  final ValueChanged<VoiceFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget chip(String label, bool selected, VoiceFilter next) => AppFilterChip(
      label: label,
      selected: selected,
      color: scheme.tertiary,
      onColor: scheme.onTertiary,
      onSelected: () => onChanged(next),
    );
    return Wrap(
      spacing: AppSpacing.xs,
      children: [
        chip(l10n.voicesFilterAll, filter.isEmpty, const VoiceFilter()),
        for (final (accent, label) in [
          (Accent.us, l10n.voicesFilterUs),
          (Accent.uk, l10n.voicesFilterUk),
        ])
          chip(label, filter.accent == accent, filter.toggleAccent(accent)),
        for (final gender in VoiceGender.values)
          chip(
            gender.label(l10n),
            filter.gender == gender,
            filter.toggleGender(gender),
          ),
      ],
    );
  }
}

/// Các thẻ giọng chia nhóm, giọng yêu thích đứng đầu. Có [onSelect] thì chọn
/// được giọng.
class VoiceGroups extends ConsumerWidget {
  const VoiceGroups({
    required this.voices,
    required this.groups,
    required this.filter,
    required this.onPlay,
    this.selected,
    this.onSelect,
    this.takenBy = const {},
    super.key,
  });

  /// Mọi giọng, theo thứ tự hiện trong nhóm Yêu thích.
  final List<TtsVoice> voices;

  /// Tên nhóm và các giọng của nhóm; giọng yêu thích tự chuyển lên đầu.
  final List<(String, List<TtsVoice>)> groups;
  final VoiceFilter filter;
  final ValueChanged<TtsVoice> onPlay;
  final TtsVoice? selected;
  final ValueChanged<TtsVoice>? onSelect;

  /// Giọng đã có người khác trong bài dùng, kèm tên người đó.
  final Map<TtsVoice, String> takenBy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoriteIds = ref.watch(favoriteVoiceIdsProvider);
    // Chờ đọc xong giọng yêu thích để danh sách không bị xếp lại.
    if (favoriteIds.isLoading) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final favorites = favoriteIds.value ?? const {};
    List<TtsVoice> shown(List<TtsVoice> voices, {required bool favorite}) => [
      for (final voice in voices)
        if (filter.matches(voice) && favorites.contains(voice.id) == favorite)
          voice,
    ];
    final sections = [
      (l10n.voicesFavorites, shown(voices, favorite: true)),
      for (final (title, voices) in groups)
        (title, shown(voices, favorite: false)),
    ].where((section) => section.$2.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sections.isEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          Text(l10n.voicesNoMatch, textAlign: TextAlign.center),
        ],
        for (final (title, voices) in sections) ...[
          _GroupTitle(title),
          for (final voice in voices)
            Padding(
              key: ValueKey(voice.id),
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _tile(voice, isFavorite: favorites.contains(voice.id)),
            ),
        ],
      ],
    );
  }

  Widget _tile(TtsVoice voice, {required bool isFavorite}) => Consumer(
    builder: (context, ref, _) => VoiceTile(
      voice: voice,
      colorIndex: ttsVoices
          .where((other) => other.pack == voice.pack)
          .toList()
          .indexOf(voice),
      isFavorite: isFavorite,
      playback: watchPlayback(ref, voice.id),
      isSelected: voice == selected,
      takenBy: takenBy[voice],
      onSelect: onSelect == null ? null : () => onSelect!(voice),
      onFavorite: () {
        final favorites = ref.read(favoriteVoiceRepositoryProvider);
        isFavorite ? favorites.remove(voice.id) : favorites.add(voice.id);
      },
      onPlay: () => onPlay(voice),
    ),
  );
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Semantics(
        header: true,
        label: title,
        excludeSemantics: true,
        child: Text(
          title.toUpperCase(),
          style: theme.textTheme.labelSmall!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
