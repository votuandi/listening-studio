import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/audio/pcm_player.dart';
import '../../core/tts/tts_backend.dart';
import '../../core/tts/tts_engine.dart';
import '../../core/tts/tts_providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_text_field.dart';
import '../../ui/app_toast.dart';
import '../../ui/tts_error_message.dart';

const _sampleText = 'The tickets cost £12.50 and the show starts at 7:30pm.';
const _voiceId = 'bf_emma';

/// Trang `/dev/textprep`, chỉ có ở flavor dev: xem từng câu được tách và đọc
/// thành chữ thế nào, và nghe thử câu đó.
class TextPrepScreen extends ConsumerStatefulWidget {
  const TextPrepScreen({super.key});

  @override
  ConsumerState<TextPrepScreen> createState() => _TextPrepScreenState();
}

class _TextPrepScreenState extends ConsumerState<TextPrepScreen> {
  final _text = TextEditingController(text: _sampleText);
  bool _isSpeaking = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _speak(String spoken) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _isSpeaking = true);
    String? message;
    try {
      final audio = await ref
          .read(ttsEngineProvider)
          .synthesize(spoken, voiceId: _voiceId, priority: TtsPriority.preview);
      if (!mounted) return;
      if (audio.unknownWords case final words when words.isNotEmpty) {
        showAppToast(context, l10n.ttsUnknownWords(words.join(', ')));
      }
      await ref.read(pcmPlayerProvider).play(audio);
    } on TtsException catch (error) {
      message = ttsErrorMessage(l10n, error);
    } on Exception {
      message = l10n.devTtsPlayFailed;
    }
    if (!mounted) return;
    setState(() => _isSpeaking = false);
    if (message != null) showAppToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Giữ trình phát sống từ lúc bấm nghe đến khi model đọc xong.
    ref.watch(pcmPlayerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.devTextPrepOpen)),
      body: ValueListenableBuilder(
        valueListenable: _text,
        builder: (context, value, _) {
          final sentences = [
            for (final paragraph in splitParagraphs(value.text))
              ...splitSentences(paragraph),
          ];
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
            ),
            itemCount: sentences.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return AppTextField(
                  label: l10n.devTextPrepInput,
                  controller: _text,
                  maxLines: 6,
                );
              }
              final sentence = sentences[index - 1];
              final spoken = readSentence(sentence).spokenText;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(sentence),
                subtitle: Text(spoken),
                trailing: IconButton(
                  tooltip: l10n.devTextPrepPlay(index),
                  icon: const Icon(Icons.play_arrow),
                  onPressed: _isSpeaking ? null : () => _speak(spoken),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
