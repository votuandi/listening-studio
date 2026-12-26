import '../core/tts/tts_backend.dart';
import '../l10n/generated/app_localizations.dart';

String ttsErrorMessage(AppLocalizations l10n, TtsException error) =>
    switch (error) {
      TtsNothingToReadException() => l10n.ttsNothingToRead,
      TtsUnreadableWordsException(:final words) => l10n.ttsUnreadableWords(
        words.join(', '),
      ),
      TtsTagException(:final count) => l10n.ttsTagProblems(count),
      TtsTextTooLongException() => l10n.ttsTextTooLong,
      TtsVoiceUnavailableException() => l10n.ttsVoiceUnavailable,
      TtsCancelledException() => l10n.ttsCancelled,
      TtsFailedException() => l10n.ttsFailed,
    };
