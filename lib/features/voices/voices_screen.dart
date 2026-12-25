import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme_extensions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';

/// Tab Giọng đọc. US-09 thay bằng danh sách giọng nghe thử được.
class VoicesScreen extends StatelessWidget {
  const VoicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      title: l10n.voicesTitle,
      background: AppBackgrounds.of(context).green,
      body: EmptyState(
        icon: Icons.mic_none_outlined,
        title: l10n.voicesEmptyTitle,
        message: l10n.voicesEmptyMessage,
      ),
    );
  }
}
