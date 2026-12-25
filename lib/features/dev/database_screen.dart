import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../data/providers.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';

final _rowCountsProvider = StreamProvider.autoDispose(
  (ref) => ref.watch(devDatabaseProvider).watchRowCounts(),
  // Báo lỗi ngay thay vì để Riverpod tự thử lại sau vòng xoay.
  retry: (_, _) => null,
);

/// Trang `/dev/db`, chỉ có ở flavor dev: số bản ghi từng bảng và nút tạo dữ
/// liệu mẫu.
class DatabaseScreen extends ConsumerStatefulWidget {
  const DatabaseScreen({super.key});

  @override
  ConsumerState<DatabaseScreen> createState() => _DatabaseScreenState();
}

class _DatabaseScreenState extends ConsumerState<DatabaseScreen> {
  bool _seeding = false;

  Future<void> _seed() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _seeding = true);
    var message = l10n.devDatabaseSeeded;
    try {
      await ref.read(devDatabaseProvider).seedSampleData();
    } on Exception {
      message = l10n.devDatabaseSeedFailed;
    }
    if (!mounted) return;
    setState(() => _seeding = false);
    showAppToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.devDatabaseTitle)),
      body: switch (ref.watch(_rowCountsProvider)) {
        AsyncValue(:final value?) => _content(l10n, value),
        AsyncError() => Center(
          child: EmptyState(
            icon: Icons.error_outline,
            title: l10n.devDatabaseErrorTitle,
            message: l10n.devDatabaseErrorMessage,
            action: AppButton(
              label: l10n.actionRetry,
              onPressed: () => ref.invalidate(appDatabaseProvider),
            ),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _content(AppLocalizations l10n, Map<String, int> counts) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        MediaQuery.paddingOf(context).bottom + AppSpacing.xxl,
      ),
      children: [
        for (final MapEntry(key: table, value: count) in counts.entries)
          ListTile(
            title: Text(table),
            trailing: Text(l10n.devDatabaseRows(count)),
          ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: l10n.devDatabaseSeed,
          onPressed: _seeding ? null : _seed,
        ),
      ],
    );
  }
}
