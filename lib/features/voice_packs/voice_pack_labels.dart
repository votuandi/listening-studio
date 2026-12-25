import 'package:material_ui/material_ui.dart';

import '../../core/models/model_manifest.dart';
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

  /// Số của [manifest], hoặc số ghi sẵn khi chưa đọc được.
  ({int sizeMb, int voiceCount}) info(ModelManifest? manifest) =>
      switch (manifest?.find(modelId)) {
        final package? => (
          sizeMb: (package.size / bytesPerMb).ceil(),
          voiceCount: package.voiceIds.length,
        ),
        null => (sizeMb: sizeMb, voiceCount: voiceCount),
      };

  ({Color background, Color foreground}) colors(ColorScheme scheme) =>
      switch (this) {
        VoicePack.standard => (
          background: scheme.primaryContainer,
          foreground: scheme.onPrimaryContainer,
        ),
        VoicePack.light => (
          background: scheme.secondaryContainer,
          foreground: scheme.onSecondaryContainer,
        ),
      };

  String accentLabel(AppLocalizations l10n) => accents.contains(Accent.uk)
      ? l10n.voicePackAccentBoth
      : l10n.voicePackAccentUs;
}
