import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/import/import_file.dart';
import '../../core/import/opened_files.dart';
import '../../core/import/passage_import.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import 'import_messages.dart';

/// Tạo bài đoạn văn mới từ mỗi tệp được mở bằng app từ app khác, dù giáo viên
/// đang ở màn nào.
class OpenedFileImporter extends ConsumerStatefulWidget {
  const OpenedFileImporter({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<OpenedFileImporter> createState() => _OpenedFileImporterState();
}

class _OpenedFileImporterState extends ConsumerState<OpenedFileImporter> {
  late final StreamSubscription<ImportFile> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = ref
        .read(openedFilesProvider)
        .listen(
          (file) => _guard(() => _import(file)),
          onError: (Object error) => _guard(() => throw error),
        );
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  Future<void> _import(ImportFile file) async {
    final passage = await readPassageFile(file);
    if (!mounted) return;
    final project = await ref
        .read(segmentRepositoryProvider)
        .createPassage(
          title: file.title.isEmpty
              ? AppLocalizations.of(context).projectTypePassage
              : file.title,
          accent: Accent.us,
          text: passage.text,
        );
    if (!mounted) return;
    unawaited(ref.read(routerProvider).push(AppRoutes.editor(project.id)));
  }

  Future<void> _guard(Future<void> Function() action) async {
    // Tệp có thể làm app khởi động: đợi màn đầu tiên hiện ra.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    try {
      await action();
    } on ImportException catch (error) {
      logImportError(ImportSource.openedFile, error);
      // Widget này bọc ngoài Navigator, còn hộp thoại cần context ở trong.
      final navigator = ref
          .read(routerProvider)
          .routerDelegate
          .navigatorKey
          .currentContext;
      if (navigator != null && navigator.mounted) {
        showImportFailure(navigator, error);
      }
    } on Object catch (error) {
      logImportError(ImportSource.openedFile, error);
      if (mounted) showAppToast(context, l10n.libraryCreateFailed);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
