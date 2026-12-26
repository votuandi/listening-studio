import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/device/share_sheet.dart';
import '../../core/import/dialogue_template.dart';
import '../../domain/character.dart';
import '../../domain/passage.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_toast.dart';
import '../../ui/tag_text.dart';

/// Đang tạo file mẫu hoặc share sheet của nó còn mở.
final dialogueTemplateProvider = NotifierProvider<DialogueTemplate, bool>(
  DialogueTemplate.new,
);

class DialogueTemplate extends Notifier<bool> {
  @override
  bool build() => false;

  /// Tạo file mẫu rồi mở share sheet. Trả về false khi không làm được; bấm lần
  /// nữa trong lúc đang làm thì bỏ qua.
  Future<bool> share(AppLocalizations l10n) async {
    if (state) return true;
    state = true;
    final openShareSheet = ref.read(shareSheetProvider);
    Directory? directory;
    try {
      final text = _text(l10n);
      final bytes = await Isolate.run(() => buildDialogueTemplate(text));
      directory = await Directory.systemTemp.createTemp('template');
      final file = File(p.join(directory.path, dialogueTemplateName));
      await file.writeAsBytes(bytes);
      await openShareSheet(file.path, mimeType: xlsxMimeType);
      return true;
    } on Exception catch (error) {
      // Thông báo của lỗi có đường dẫn trong máy nên chỉ ghi tên kiểu.
      debugPrint('Template share failed: ${error.runtimeType}');
      return false;
    } finally {
      try {
        await directory?.delete(recursive: true);
      } on FileSystemException {
        // Nằm trong thư mục tạm, hệ điều hành sẽ dọn.
      }
      if (ref.mounted) state = false;
    }
  }
}

DialogueTemplateText _text(AppLocalizations l10n) => (
  sheet: l10n.templateSheet,
  speaker: l10n.templateSpeaker,
  line: l10n.templateLine,
  guideSheet: l10n.templateGuideSheet,
  guide: l10n
      .templateGuide(
        minCharacters,
        maxCharacters,
        maxCharacterNameLength,
        maxPassageWords,
        spellExample,
        digitsExample,
        sayExample,
      )
      .split('\n'),
);

/// Mở share sheet cho file mẫu, báo ngắn khi không được.
Future<void> shareDialogueTemplate(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final shared = await ref.read(dialogueTemplateProvider.notifier).share(l10n);
  if (!shared && context.mounted) showAppToast(context, l10n.templateFailed);
}

/// Mục "Tải file mẫu" ở màn xem trước import.
class DialogueTemplateTile extends ConsumerWidget {
  const DialogueTemplateTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      leading: const Icon(Icons.file_download_outlined),
      title: Text(
        l10n.templateDownload,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: Text(l10n.templateDownloadHint),
      enabled: !ref.watch(dialogueTemplateProvider),
      onTap: () => shareDialogueTemplate(context, ref),
    );
  }
}
