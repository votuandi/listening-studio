import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';

/// Tab Thư viện. US-11 thêm danh sách bài và nút tạo bài.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      eyebrow: l10n.libraryGreeting,
      title: l10n.libraryTitle,
      background: AppBackgrounds.of(context).orange,
      body: EmptyState(
        icon: Icons.headphones_outlined,
        title: l10n.libraryEmptyTitle,
        message: l10n.libraryEmptyMessage,
      ),
    );
  }
}
