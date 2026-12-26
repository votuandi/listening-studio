import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/tts/tts_backend.dart';
import '../../core/tts/tts_voices.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_filter_chip.dart';
import '../../ui/app_text_field.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';
import '../../ui/tts_error_message.dart';
import '../voice_packs/voice_pack_banner.dart';
import '../voice_packs/voice_pack_labels.dart';
import 'voice_list_controller.dart';
import 'voice_preview.dart';
import 'voice_tile.dart';

/// Tab Giọng đọc: các giọng của gói đang dùng, nghe thử và đánh dấu yêu thích.
class VoicesScreen extends ConsumerWidget {
  const VoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pack = ref.watch(activeVoicePackProvider);
    if (pack == null) return const _NoVoices();
    final voices = [
      for (final voice in ttsVoices)
        if (voice.pack == pack) voice,
    ];
    return TabPage(
      title: l10n.voicesTitle,
      subtitle: l10n.voicesSubtitle(pack.name(l10n), voices.length),
      background: AppBackgrounds.of(context).green,
      centerBody: false,
      body: _VoiceList(voices),
    );
  }
}

class _NoVoices extends ConsumerWidget {
  const _NoVoices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Đã yêu cầu tải thì thẻ tiến trình thay cho nút tải.
    final missing = ref.watch(voicePackStatusProvider) is VoicePackMissing;
    return TabPage(
      title: l10n.voicesTitle,
      background: AppBackgrounds.of(context).green,
      banner: missing ? null : const VoicePackBanner(),
      body: EmptyState(
        icon: Icons.mic_none_outlined,
        title: l10n.voicesEmptyTitle,
        message: l10n.voicesEmptyMessage,
        action: missing
            ? AppButton(
                label: l10n.voicesDownload,
                icon: Icons.download_outlined,
                onPressed: () => context.push(AppRoutes.voicePacks),
              )
            : null,
      ),
    );
  }
}

class _VoiceList extends ConsumerStatefulWidget {
  const _VoiceList(this.voices);

  final List<TtsVoice> voices;

  @override
  ConsumerState<_VoiceList> createState() => _VoiceListState();
}

class _VoiceListState extends ConsumerState<_VoiceList> {
  TextEditingController? _sample;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sample ??= TextEditingController(
      text: AppLocalizations.of(context).voicesSampleText,
    );
    // Khung 3 tab giữ màn này sống khi sang tab khác, chỉ tắt ticker của nó.
    if (!TickerMode.valuesOf(context).enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(voicePreviewProvider.notifier).stop();
      });
    }
  }

  @override
  void dispose() {
    _sample?.dispose();
    super.dispose();
  }

  Future<void> _toggle(TtsVoice voice) async {
    FocusScope.of(context).unfocus();
    final l10n = AppLocalizations.of(context);
    String? error;
    try {
      await ref
          .read(voicePreviewProvider.notifier)
          .toggle(voice.id, _sample!.text);
    } on TtsException catch (e) {
      error = ttsErrorMessage(l10n, e);
    } on Exception {
      error = l10n.voicesPlayFailed;
    }
    if (error != null && mounted) showAppToast(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(voicePreviewProvider, (_, preview) {
      if (preview case (
        voiceId: _,
        isPlaying: true,
        unknownWords: [_, ...] && final words,
      )) {
        showAppToast(context, l10n.ttsUnknownWords(words.join(', ')));
      }
    });
    final filter = ref.watch(voiceFilterProvider);
    final favoriteIds = ref.watch(favoriteVoiceIdsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: l10n.voicesSampleLabel,
          controller: _sample,
          maxLines: null,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: AppSpacing.xs),
        _Filters(filter),
        // Chờ đọc xong giọng yêu thích để danh sách không bị xếp lại.
        if (!favoriteIds.isLoading)
          ..._groups(l10n, filter, favoriteIds.value ?? const {}),
      ],
    );
  }

  List<Widget> _groups(
    AppLocalizations l10n,
    VoiceFilter filter,
    Set<String> favoriteIds,
  ) {
    final shown = widget.voices.where(filter.matches).toList();
    if (shown.isEmpty) {
      return [
        const SizedBox(height: AppSpacing.xl),
        Text(l10n.voicesNoMatch, textAlign: TextAlign.center),
      ];
    }
    final favorites = [
      for (final voice in shown)
        if (favoriteIds.contains(voice.id)) voice,
    ];
    List<TtsVoice> others(Accent accent) => [
      for (final gender in VoiceGender.values)
        for (final voice in shown)
          if (voice.accent == accent &&
              voice.gender == gender &&
              !favoriteIds.contains(voice.id))
            voice,
    ];
    return [
      for (final (title, voices) in [
        (l10n.voicesFavorites, favorites),
        (l10n.voicesGroupUk, others(Accent.uk)),
        (l10n.voicesGroupUs, others(Accent.us)),
      ])
        if (voices.isNotEmpty) ...[
          _GroupTitle(title),
          for (final voice in voices)
            Padding(
              key: ValueKey(voice.id),
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _tile(voice, isFavorite: favoriteIds.contains(voice.id)),
            ),
        ],
    ];
  }

  Widget _tile(TtsVoice voice, {required bool isFavorite}) {
    return Consumer(
      builder: (context, ref, _) {
        final preview = ref.watch(
          voicePreviewProvider.select(
            (state) => state?.voiceId == voice.id ? state : null,
          ),
        );
        return VoiceTile(
          voice: voice,
          colorIndex: widget.voices.indexOf(voice),
          isFavorite: isFavorite,
          playback: switch (preview) {
            null => VoicePlayback.idle,
            (voiceId: _, isPlaying: false, unknownWords: _) =>
              VoicePlayback.preparing,
            _ => VoicePlayback.playing,
          },
          onFavorite: () {
            final favorites = ref.read(favoriteVoiceRepositoryProvider);
            isFavorite ? favorites.remove(voice.id) : favorites.add(voice.id);
          },
          onPlay: () => _toggle(voice),
        );
      },
    );
  }
}

class _Filters extends ConsumerWidget {
  const _Filters(this.filter);

  final VoiceFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget chip(String label, bool selected, VoiceFilter next) => AppFilterChip(
      label: label,
      selected: selected,
      color: scheme.tertiary,
      onColor: scheme.onTertiary,
      onSelected: () => ref.read(voiceFilterProvider.notifier).set(next),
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
