import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../core/tts/tts_voices.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text_field.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';
import '../voice_packs/voice_pack_banner.dart';
import '../voice_packs/voice_pack_labels.dart';
import 'voice_groups.dart';
import 'voice_list_controller.dart';
import 'voice_preview.dart';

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

class _VoiceListState extends ConsumerState<_VoiceList> with VoicePreviewing {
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

  @override
  void showPreviewMessage(String message) => showAppToast(context, message);

  void _toggle(TtsVoice voice) {
    FocusScope.of(context).unfocus();
    unawaited(togglePreview(voice.id, _sample!.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    listenForUnknownWords();
    final filter = ref.watch(voiceFilterProvider);
    List<TtsVoice> group(Accent accent) => [
      for (final gender in VoiceGender.values)
        for (final voice in widget.voices)
          if (voice.accent == accent && voice.gender == gender) voice,
    ];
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
        VoiceFilters(
          filter,
          onChanged: ref.read(voiceFilterProvider.notifier).set,
        ),
        VoiceGroups(
          voices: widget.voices,
          groups: [
            (l10n.voicesGroupUk, group(Accent.uk)),
            (l10n.voicesGroupUs, group(Accent.us)),
          ],
          filter: filter,
          onPlay: _toggle,
        ),
      ],
    );
  }
}
