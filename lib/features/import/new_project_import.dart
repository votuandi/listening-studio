import 'package:material_ui/material_ui.dart';

import '../../core/import/dialogue_import.dart';
import '../../core/import/import_file.dart';
import '../../core/import/passage_import.dart';
import '../../data/repositories/segment_repository.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import 'import_preview_screen.dart';

/// Tạo bài mới từ [file]: đoạn văn thì tạo ngay, hội thoại thì qua màn xem
/// trước. Null khi giáo viên huỷ. Ném [ImportException] khi không đọc được, và
/// lỗi của DB khi không tạo được đoạn văn. [context] phải nằm dưới Navigator.
Future<Project?> importNewProject(
  BuildContext context,
  SegmentRepository segments,
  ImportFile file, {
  required ProjectType type,
  required ImportSource source,
}) async {
  final l10n = AppLocalizations.of(context);
  if (type == ProjectType.passage) {
    final passage = await readPassageFile(file);
    return segments.createPassage(
      title: file.title.isEmpty ? l10n.projectTypePassage : file.title,
      accent: ProjectAccent.us,
      text: passage.text,
    );
  }
  final sheets = await readDialogueFile(file);
  if (!context.mounted) return null;
  Project? project;
  await showImportPreview(
    context,
    fileName: file.name,
    sheets: sheets,
    onImport: (turns) async {
      try {
        project = await segments.createDialogue(
          title: file.title.isEmpty ? l10n.projectTypeDialogue : file.title,
          accent: ProjectAccent.us,
          turns: turns,
        );
        return true;
      } on Exception catch (error) {
        logImportError(source, error);
        if (context.mounted) showAppToast(context, l10n.libraryCreateFailed);
        return false;
      }
    },
  );
  return project;
}
