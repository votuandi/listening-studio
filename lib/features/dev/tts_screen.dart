import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/audio/pcm_player.dart';
import '../../core/tts/tts_backend.dart';
import '../../core/tts/tts_engine.dart';
import '../../core/tts/tts_providers.dart';
import '../../core/tts/tts_voices.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text_field.dart';

const _sampleText = 'Hello, my name is Anna.';
const _stressCount = 50;

const _stressSentences = [
  'Good morning, class.',
  'Please open your books.',
  'The train leaves at noon.',
  'Where is the library?',
  'She bought a new umbrella.',
  'We are going to the museum.',
  'Can I have the menu, please?',
  'The weather is cold today.',
  'He plays football after school.',
  'Thank you for your help.',
];

/// Trang `/dev/tts`, chỉ có ở flavor dev: đọc thử một câu, và sinh liên tục 50
/// câu trong lúc kéo thả danh sách để xem giao diện có giật không.
class TtsScreen extends ConsumerStatefulWidget {
  const TtsScreen({super.key});

  @override
  ConsumerState<TtsScreen> createState() => _TtsScreenState();
}

class _TtsScreenState extends ConsumerState<TtsScreen> {
  final _text = TextEditingController(text: _sampleText);
  final _rows = [for (var i = 0; i < _stressCount; i++) i];
  late final TtsEngine _engine = ref.read(ttsEngineProvider);
  String _voiceId = 'bf_emma';

  bool _speaking = false;
  String? _speakResult;

  /// Tác vụ đang chạy, `null` khi rảnh.
  String? _stressJob;
  int _stressDone = 0;
  String? _stressResult;

  @override
  void dispose() {
    if (_stressJob case final job?) _engine.cancel(job);
    _text.dispose();
    super.dispose();
  }

  Future<void> _speak() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _speaking = true;
      _speakResult = null;
    });
    final watch = Stopwatch()..start();
    PcmAudio? audio;
    String result;
    try {
      audio = await _engine.synthesize(
        _text.text,
        voiceId: _voiceId,
        priority: TtsPriority.preview,
      );
      final elapsed = watch.elapsedMilliseconds;
      result = l10n.devTtsMetrics(
        elapsed,
        audio.durationMs,
        (elapsed / audio.durationMs).toStringAsFixed(2),
      );
    } on TtsException catch (error) {
      result = _errorMessage(l10n, error);
    }
    if (!mounted) return;
    setState(() {
      _speaking = false;
      _speakResult = result;
    });
    if (audio == null) return;
    try {
      await ref.read(pcmPlayerProvider).play(audio);
    } on Exception {
      if (mounted) setState(() => _speakResult = l10n.devTtsPlayFailed);
    }
  }

  Future<void> _stress() async {
    final l10n = AppLocalizations.of(context);
    final job = 'dev-stress-${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _stressJob = job;
      _stressDone = 0;
      _stressResult = null;
    });
    String? result;
    for (var i = 0; i < _stressCount && result == null; i++) {
      try {
        await _engine.synthesize(
          _stressSentences[i % _stressSentences.length],
          voiceId: _voiceId,
          jobId: job,
        );
        if (!mounted) return;
        setState(() => _stressDone = i + 1);
      } on TtsCancelledException {
        developer.log('cancelled at ${i + 1}/$_stressCount', name: 'tts');
        result = l10n.devTtsCancelled(i + 1, _stressCount);
      } on TtsException catch (error) {
        result = _errorMessage(l10n, error);
      }
    }
    if (!mounted) return;
    setState(() {
      _stressJob = null;
      _stressResult = result ?? l10n.devTtsStressDone(_stressCount);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Giữ trình phát sống từ lúc bấm Đọc đến khi model đọc xong.
    ref.watch(pcmPlayerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.devTtsTitle)),
      body: ReorderableListView.builder(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.md,
          AppSpacing.screen,
          MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
        ),
        header: _controls(l10n),
        itemCount: _rows.length,
        onReorderItem: (from, to) =>
            setState(() => _rows.insert(to, _rows.removeAt(from))),
        itemBuilder: (context, index) {
          final row = _rows[index];
          return ListTile(
            key: ValueKey(row),
            leading: Icon(
              row < _stressDone ? Icons.check_circle : Icons.circle_outlined,
            ),
            title: Text(l10n.devTtsRow(row + 1)),
          );
        },
      ),
    );
  }

  Widget _controls(AppLocalizations l10n) {
    final stressJob = _stressJob;
    final stressStatus = stressJob == null
        ? _stressResult
        : l10n.devTtsStressProgress(_stressDone, _stressCount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(label: l10n.devTtsText, controller: _text, maxLines: null),
        const SizedBox(height: AppSpacing.md),
        DropdownMenu<String>(
          label: Text(l10n.devTtsVoice),
          expandedInsets: EdgeInsets.zero,
          requestFocusOnTap: false,
          initialSelection: _voiceId,
          onSelected: (id) => setState(() => _voiceId = id ?? _voiceId),
          dropdownMenuEntries: [
            for (final voice in ttsVoices)
              DropdownMenuEntry(value: voice.id, label: voice.id),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: _speaking ? l10n.devTtsSpeaking : l10n.devTtsSpeak,
          onPressed: _speaking ? null : _speak,
        ),
        if (_speakResult case final result?) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(result),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: stressJob == null
              ? l10n.devTtsStress(_stressCount)
              : l10n.actionCancel,
          variant: AppButtonVariant.outline,
          onPressed: stressJob == null
              ? _stress
              : () => _engine.cancel(stressJob),
        ),
        if (stressStatus != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(stressStatus),
        ],
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}

String _errorMessage(AppLocalizations l10n, TtsException error) =>
    switch (error) {
      TtsNothingToReadException() => l10n.ttsNothingToRead,
      TtsUnreadableWordsException(:final words) => l10n.ttsUnreadableWords(
        words.join(', '),
      ),
      TtsTextTooLongException() => l10n.ttsTextTooLong,
      TtsVoiceUnavailableException() => l10n.ttsVoiceUnavailable,
      TtsCancelledException() => l10n.ttsCancelled,
      TtsFailedException() => l10n.ttsFailed,
    };
