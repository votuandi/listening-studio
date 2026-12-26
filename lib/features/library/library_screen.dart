import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_theme_extensions.dart';
import '../../core/import/dialogue_import.dart';
import '../../core/import/import_file.dart';
import '../../core/import/passage_import.dart';
import '../../core/models/voice_pack_status.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../domain/project_summary.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_filter_chip.dart';
import '../../ui/app_toast.dart';
import '../../ui/empty_state.dart';
import '../../ui/tab_page.dart';
import '../import/import_messages.dart';
import '../import/new_project_import.dart';
import '../voice_packs/voice_pack_banner.dart';
import 'library_controller.dart';
import 'library_labels.dart';
import 'new_project_sheet.dart';
import 'project_card.dart';

/// Tab Thư viện: danh sách bài nghe, tìm, lọc, sắp xếp và tạo bài mới.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  bool _creating = false;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_creating) return;
    _creating = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      final choice = await showNewProjectSheet(context);
      if (choice == null || !mounted) return;
      final (:type, :fromFile) = choice;
      final project = fromFile
          ? await _importFile(type)
          : await _createEmpty(type);
      if (project == null || !mounted) return;
      // Để khi quay lại thấy ngay thẻ mới.
      _search.clear();
      ref.read(libraryFilterProvider.notifier).reveal(type);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _open(project, isNew: !fromFile);
    } finally {
      _creating = false;
    }
  }

  Future<Project?> _createEmpty(ProjectType type) async {
    final l10n = AppLocalizations.of(context);
    final date = dayMonth(DateTime.now());
    try {
      return await ref
          .read(projectRepositoryProvider)
          .createNumbered(
            titleFor: (number) => l10n.libraryDefaultTitle(date, number),
            type: type,
            accent: ProjectAccent.us,
          );
    } on Exception {
      if (mounted) showAppToast(context, l10n.libraryCreateFailed);
      return null;
    }
  }

  Future<Project?> _importFile(ProjectType type) async {
    final pick = ref.read(switch (type) {
      ProjectType.passage => pickPassageFileProvider,
      ProjectType.dialogue => pickDialogueFileProvider,
    });
    try {
      final file = await pick();
      if (file == null || !mounted) return null;
      return await importNewProject(
        context,
        ref.read(segmentRepositoryProvider),
        file,
        type: type,
        source: ImportSource.picker,
      );
    } on ImportException catch (error) {
      logImportError(ImportSource.picker, error);
      if (mounted) showImportFailure(context, error);
    } on Exception catch (error) {
      logImportError(ImportSource.picker, error);
      if (mounted) {
        showAppToast(context, AppLocalizations.of(context).libraryCreateFailed);
      }
    }
    return null;
  }

  void _open(Project project, {bool isNew = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.push(AppRoutes.editor(project.id, isNew: isNew));
  }

  void _play(Project project) {
    FocusManager.instance.primaryFocus?.unfocus();
    context.push(AppRoutes.player(project.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (ref.watch(projectSummariesProvider)) {
      AsyncError() => _message(
        EmptyState(
          icon: Icons.error_outline,
          title: l10n.libraryErrorTitle,
          message: l10n.libraryErrorMessage,
          action: AppButton(
            label: l10n.actionRetry,
            onPressed: () => ref.invalidate(appDatabaseProvider),
          ),
        ),
      ),
      AsyncData(value: []) => _message(_empty(l10n)),
      AsyncData(:final value) => _list(l10n, value),
      // Đọc DB chỉ mất vài khung hình, vòng xoay sẽ nháy.
      _ => _message(const SizedBox.shrink()),
    };
  }

  Widget _message(Widget body) {
    final l10n = AppLocalizations.of(context);
    return TabPage(
      eyebrow: l10n.libraryGreeting,
      title: l10n.libraryTitle,
      background: AppBackgrounds.of(context).orange,
      banner: const VoicePackBanner(),
      body: body,
    );
  }

  Widget _empty(AppLocalizations l10n) {
    final downloading = ref.watch(
      voicePackStatusProvider.select(
        (status) => status is VoicePackDownloading,
      ),
    );
    return EmptyState(
      icon: Icons.headphones_outlined,
      title: l10n.libraryEmptyTitle,
      message: downloading
          ? l10n.libraryEmptyDownloadingMessage
          : l10n.libraryEmptyMessage,
      action: AppButton(
        label: l10n.libraryCreateFirst,
        icon: Icons.add,
        size: AppButtonSize.large,
        onPressed: _create,
      ),
    );
  }

  Widget _list(AppLocalizations l10n, List<ProjectSummary> all) {
    final filter = ref.watch(libraryFilterProvider);
    ref.watch(minuteTickProvider);
    final now = DateTime.now();
    final shown = filter.apply(all);
    return Stack(
      children: [
        TabPage.slivers(
          eyebrow: l10n.libraryGreeting,
          title: l10n.libraryTitle,
          background: AppBackgrounds.of(context).purple,
          banner: const VoicePackBanner(),
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(
              child: _Controls(
                search: _search,
                filter: filter,
                shownCount: shown.length,
              ),
            ),
            if (shown.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xl),
                  child: Text(l10n.libraryNoMatch, textAlign: TextAlign.center),
                ),
              )
            else
              SliverList.builder(
                itemCount: shown.length,
                itemBuilder: (context, index) {
                  final summary = shown[index];
                  return Padding(
                    key: ValueKey(summary.project.id),
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: ProjectCard(
                      summary: summary,
                      now: now,
                      onTap: () => _open(summary.project),
                      onPlay: () => _play(summary.project),
                    ),
                  );
                },
              ),
            // Chừa chỗ để nút ＋ không che thẻ cuối.
            const SliverToBoxAdapter(child: SizedBox(height: AppSize.fab)),
          ],
        ),
        Positioned(
          right: AppSpacing.screen,
          // Thanh điều hướng nổi nằm trong padding đáy.
          bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.md,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.fab),
              boxShadow: AppElevation.of(context).buttonOrange,
            ),
            child: FloatingActionButton(
              heroTag: null,
              onPressed: _create,
              tooltip: l10n.newProjectTitle,
              child: const Icon(Icons.add, size: 30),
            ),
          ),
        ),
      ],
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls({
    required this.search,
    required this.filter,
    required this.shownCount,
  });

  final TextEditingController search;
  final LibraryFilter filter;
  final int shownCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final controller = ref.read(libraryFilterProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchBar(
          controller: search,
          hintText: l10n.librarySearchHint,
          leading: Icon(Icons.search, color: scheme.onSurfaceVariant),
          trailing: [
            if (filter.query.isNotEmpty)
              IconButton(
                onPressed: () {
                  search.clear();
                  controller.search('');
                },
                tooltip: l10n.librarySearchClear,
                icon: const Icon(Icons.close),
              ),
          ],
          textInputAction: TextInputAction.search,
          onChanged: controller.search,
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          children: [
            for (final type in [null, ...ProjectType.values])
              AppFilterChip(
                label: type?.label(l10n) ?? l10n.libraryFilterAll,
                icon: type?.icon,
                selected: filter.type == type,
                color: scheme.primary,
                onColor: scheme.onPrimary,
                onSelected: () => controller.showType(type),
              ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.libraryCount(shownCount),
              style: theme.textTheme.bodySmall!.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            _SortMenu(filter.sort),
          ],
        ),
      ],
    );
  }
}

class _SortMenu extends ConsumerWidget {
  const _SortMenu(this.sort);

  final LibrarySort sort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    String label(LibrarySort sort) => switch (sort) {
      LibrarySort.recentlyEdited => l10n.librarySortEdited,
      LibrarySort.title => l10n.librarySortTitle,
      LibrarySort.recentlyCreated => l10n.librarySortCreated,
    };
    return MenuAnchor(
      menuChildren: [
        for (final option in LibrarySort.values)
          RadioMenuButton<LibrarySort>(
            value: option,
            groupValue: sort,
            onChanged: (_) =>
                ref.read(libraryFilterProvider.notifier).sortBy(option),
            child: Text(label(option)),
          ),
      ],
      builder: (context, menu, _) => TextButton.icon(
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          textStyle: Theme.of(context).textTheme.labelMedium,
        ),
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.keyboard_arrow_down, size: 18),
        label: Text(
          label(sort),
          semanticsLabel: l10n.librarySortLabel(label(sort)),
        ),
      ),
    );
  }
}
