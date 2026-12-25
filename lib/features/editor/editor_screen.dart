import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/empty_state.dart';
import 'passage_editor.dart';
import 'title_field.dart';

typedef _Draft = ({Project project, String text});

/// Màn soạn bài: khung soạn đoạn văn, hoặc (mới có tiêu đề, chờ US-18) hội
/// thoại.
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({required this.projectId, this.isNew = false, super.key});

  final int projectId;

  /// Bài vừa tạo: đặt con trỏ sẵn để gõ.
  final bool isNew;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  /// Đọc riêng cho mỗi lần mở, không qua provider: mở lại bài khi màn cũ còn
  /// đang đóng mà dùng chung kết quả thì sẽ soạn tiếp trên bản cũ.
  late Future<_Draft?> _draft = _load();

  Future<_Draft?> _load() async {
    final projects = ref.read(projectRepositoryProvider);
    final segments = ref.read(segmentRepositoryProvider);
    final project = await projects.findById(widget.projectId);
    if (project == null) return null;
    final text = switch (project.type) {
      ProjectType.passage => await segments.readPassage(project.id),
      ProjectType.dialogue => '',
    };
    return (project: project, text: text);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _draft,
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context);
      if (snapshot.connectionState != ConnectionState.done) {
        return Scaffold(appBar: AppBar());
      }
      if (snapshot.hasError) {
        return _message(
          EmptyState(
            icon: Icons.error_outline,
            title: l10n.editorErrorTitle,
            message: l10n.libraryErrorMessage,
            action: AppButton(
              label: l10n.actionRetry,
              onPressed: () => setState(() => _draft = _load()),
            ),
          ),
        );
      }
      return switch (snapshot.data) {
        null => _message(
          EmptyState(
            icon: Icons.search_off,
            title: l10n.editorMissingTitle,
            message: l10n.editorMissingMessage,
          ),
        ),
        (:final project, :final text) => switch (project.type) {
          ProjectType.passage => PassageEditor(
            project: project,
            text: text,
            isNew: widget.isNew,
          ),
          ProjectType.dialogue => _DialogueEditor(project, isNew: widget.isNew),
        },
      };
    },
  );

  Widget _message(Widget child) => Scaffold(
    appBar: AppBar(),
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: child,
      ),
    ),
  );
}

class _DialogueEditor extends StatelessWidget {
  const _DialogueEditor(this.project, {required this.isNew});

  final Project project;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.editorDialogueTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          TitleField(project, isNew: isNew, autofocus: isNew),
          const SizedBox(height: AppSpacing.lg),
          Text(
            l10n.editorContentUnavailable,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
