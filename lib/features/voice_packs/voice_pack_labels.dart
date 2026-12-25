import '../../domain/project.dart';
import '../../domain/voice_pack.dart';
import '../../l10n/generated/app_localizations.dart';

extension VoicePackLabels on VoicePack {
  String name(AppLocalizations l10n) => switch (this) {
    VoicePack.standard => l10n.voicePackStandard,
    VoicePack.light => l10n.voicePackLight,
  };

  String message(AppLocalizations l10n) => switch (this) {
    VoicePack.standard => l10n.voicePackStandardMessage,
    VoicePack.light => l10n.voicePackLightMessage,
  };

  String accentLabel(AppLocalizations l10n) => accents.contains(Accent.uk)
      ? l10n.voicePackAccentBoth
      : l10n.voicePackAccentUs;
}
