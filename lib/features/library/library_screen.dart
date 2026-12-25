import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme_extensions.dart';
import '../../core/models/voice_pack_status.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';
import '../voice_packs/voice_pack_banner.dart';

/// Tab Thư viện. US-11 thêm danh sách bài và nút tạo bài.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final downloading = ref.watch(
      voicePackStatusProvider.select(
        (status) => status is VoicePackDownloading,
      ),
    );
    return TabPage(
      eyebrow: l10n.libraryGreeting,
      title: l10n.libraryTitle,
      background: AppBackgrounds.of(context).orange,
      banner: const VoicePackBanner(),
      body: EmptyState(
        icon: Icons.headphones_outlined,
        title: l10n.libraryEmptyTitle,
        message: downloading
            ? l10n.libraryEmptyDownloadingMessage
            : l10n.libraryEmptyMessage,
      ),
    );
  }
}
