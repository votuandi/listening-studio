import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart' show ReadingRule;

import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../data/providers.dart';
import '../../domain/vietnamese_text.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';
import '../voices/voice_preview.dart';
import '../voices/voice_tile.dart';
import 'dictionary_file.dart';
import 'pronunciation_dialog.dart';

/// Từ điển phát âm dùng chung cho mọi bài: tìm, nghe thử, thêm, sửa, xoá, import
/// và export. Mở từ Cài đặt.
class DictionaryScreen extends ConsumerStatefulWidget {
  const DictionaryScreen({super.key});

  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen>
    with VoicePreviewing {
  final _search = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void showPreviewMessage(String message) => showAppToast(context, message);

  /// Chặn bấm hai lần khi trình chọn tệp hay hộp thoại đang mở.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([ReadingRule? rule]) => _run(() async {
    FocusManager.instance.primaryFocus?.unfocus();
    stopVoicePreview(ProviderScope.containerOf(context));
    await showPronunciationDialog(context, rule: rule);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    listenForUnknownWords();
    final state = ref.watch(dictionaryRulesProvider);
    final rules = state.value;
    final query = foldVietnamese(_search.text.trim());
    final shown = [
      for (final rule in rules ?? const <ReadingRule>[])
        if (foldVietnamese(rule.word).contains(query) ||
            foldVietnamese(rule.reading).contains(query))
          rule,
    ]..sort((a, b) => compareVietnamese(a.word, b.word));
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppBackgrounds.of(context).orange),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          centerTitle: false,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.dictionaryTitle,
              style: theme.textTheme.headlineSmall,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: _FileMenu(
                onImport: _busy
                    ? null
                    : () => _run(() => importDictionary(context, ref)),
                onExport: _busy || (rules ?? const []).isEmpty
                    ? null
                    : () => _run(() => exportDictionary(context, ref, rules!)),
              ),
            ),
          ],
        ),
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              sliver: SliverList.list(
                children: [
                  Text(
                    l10n.dictionaryScope,
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SearchBar(
                    controller: _search,
                    hintText: l10n.dictionarySearch,
                    leading: Icon(
                      Icons.search,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    trailing: [
                      if (_search.text.isNotEmpty)
                        IconButton(
                          onPressed: () => setState(_search.clear),
                          tooltip: l10n.librarySearchClear,
                          icon: const Icon(Icons.close),
                        ),
                    ],
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const _Tip(),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
            if (shown.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  0,
                  AppSpacing.screen,
                  AppSpacing.lg,
                ),
                sliver: DecoratedSliver(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.of(context).cardBorder),
                    boxShadow: AppElevation.of(context).card,
                  ),
                  sliver: SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    sliver: SliverList.separated(
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) => _Entry(
                        shown[i],
                        onPlay: () =>
                            toggleReadingPreview(_previewOf(shown[i])),
                        onEdit: _busy ? null : () => _edit(shown[i]),
                      ),
                    ),
                  ),
                ),
              )
            else if (state.hasError || rules != null)
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                sliver: SliverToBoxAdapter(
                  child: state.hasError
                      ? EmptyState(
                          icon: Icons.error_outline,
                          title: l10n.dictionaryNotLoaded,
                          message: l10n.dictionaryNotLoadedMessage,
                        )
                      : query.isEmpty
                      ? EmptyState(
                          icon: Icons.menu_book_outlined,
                          title: l10n.dictionaryEmptyTitle,
                          message: l10n.dictionaryEmptyMessage,
                        )
                      : EmptyState(
                          icon: Icons.search_off,
                          title: l10n.dictionaryNoMatchTitle,
                          message: l10n.dictionaryNoMatchMessage,
                        ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.xs,
            AppSpacing.screen,
            AppSpacing.lg,
          ),
          child: AppButton(
            label: l10n.dictionaryAdd,
            icon: Icons.add,
            size: AppButtonSize.large,
            onPressed: _busy ? null : _edit,
          ),
        ),
      ),
    );
  }
}

ReadingPreview _previewOf(ReadingRule rule) =>
    (word: rule.word, reading: rule.reading);

class _FileMenu extends StatelessWidget {
  const _FileMenu({required this.onImport, required this.onExport});

  final VoidCallback? onImport;
  final VoidCallback? onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.file_upload_outlined),
          onPressed: onImport,
          child: Text(l10n.dictionaryImportCsv),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.file_download_outlined),
          onPressed: onExport,
          child: Text(l10n.dictionaryExportCsv),
        ),
      ],
      builder: (_, menu, _) => IconButton(
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        tooltip: l10n.dictionaryFileMenu,
        icon: const Icon(Icons.more_vert),
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSecondaryContainer;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Icon(Icons.info_outline, size: 20, color: color),
            Expanded(
              child: Text(
                l10n.dictionaryTip,
                style: theme.textTheme.bodySmall!.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Entry extends ConsumerWidget {
  const _Entry(this.rule, {required this.onPlay, required this.onEdit});

  final ReadingRule rule;
  final VoidCallback onPlay;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        spacing: AppSpacing.xs,
        children: [
          Expanded(
            child: Semantics(
              label: l10n.dictionaryEntry(rule.word, rule.reading),
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.xxs,
                    children: [
                      Text(rule.word, style: theme.textTheme.titleMedium),
                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: scheme.secondary,
                      ),
                      Text(
                        rule.reading,
                        style: theme.textTheme.labelLarge!.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (rule.matchCase)
                    Text(
                      l10n.dictionaryMatchCase,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
          TextPreviewButton(
            playback: watchPlayback(ref, _previewOf(rule)),
            playLabel: l10n.dictionaryPlay(rule.word),
            stopLabel: l10n.dictionaryStop(rule.word),
            onPressed: onPlay,
          ),
          IconButton.outlined(
            onPressed: onEdit,
            tooltip: l10n.dictionaryEdit(rule.word),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
    );
  }
}
