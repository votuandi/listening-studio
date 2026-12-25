import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text_field.dart';
import '../../ui/empty_state.dart';

/// Bài đang mở; null khi bài không còn.
final _projectProvider = FutureProvider.autoDispose.family<Project?, int>(
  (ref, id) => ref.watch(projectRepositoryProvider).findById(id),
  retry: (_, _) => null,
);

/// Màn soạn bài. Hiện mới sửa được tiêu đề; US-12 thêm khung soạn đoạn văn,
/// US-18 thêm danh sách lượt thoại.
class EditorScreen extends ConsumerWidget {
  const EditorScreen({required this.projectId, this.isNew = false, super.key});

  final int projectId;

  /// Bài vừa tạo: chọn sẵn cả tiêu đề mặc định để gõ đè.
  final bool isNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final project = ref.watch(_projectProvider(projectId));
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (project.value?.type) {
          ProjectType.passage => l10n.editorPassageTitle,
          ProjectType.dialogue => l10n.editorDialogueTitle,
          null => '',
        }),
      ),
      body: switch (project) {
        AsyncData(value: final project?) => _TitleEditor(
          project,
          selectTitle: isNew,
        ),
        AsyncData() => _message(
          EmptyState(
            icon: Icons.search_off,
            title: l10n.editorMissingTitle,
            message: l10n.editorMissingMessage,
          ),
        ),
        AsyncError() => _message(
          EmptyState(
            icon: Icons.error_outline,
            title: l10n.editorErrorTitle,
            message: l10n.libraryErrorMessage,
            action: AppButton(
              label: l10n.actionRetry,
              onPressed: () => ref.invalidate(_projectProvider(projectId)),
            ),
          ),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _message(Widget child) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: child,
    ),
  );
}

class _TitleEditor extends ConsumerStatefulWidget {
  const _TitleEditor(this.project, {required this.selectTitle});

  final Project project;
  final bool selectTitle;

  @override
  ConsumerState<_TitleEditor> createState() => _TitleEditorState();
}

class _TitleEditorState extends ConsumerState<_TitleEditor> {
  late final _title = TextEditingController(text: widget.project.title);
  final _focus = FocusNode();
  late String? _saved = widget.project.title;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.selectTitle) {
      _title.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _title.text.length,
      );
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Lưu ngay từng lần gõ để không mất khi rời màn hay app bị tắt. Xoá trống
  /// thì trả lại tiêu đề lúc mở bài, không giữ mấy chữ gõ dở.
  Future<void> _save(String text) async {
    final l10n = AppLocalizations.of(context);
    final typed = text.trim();
    setState(() => _error = typed.isEmpty ? l10n.editorTitleEmpty : null);
    final title = typed.isEmpty ? widget.project.title : typed;
    if (title == _saved) return;
    _saved = title;
    var saved = false;
    try {
      saved = await ref
          .read(projectRepositoryProvider)
          .update(widget.project.copyWith(title: title));
    } on Exception {
      // Báo ở dưới, chung với trường hợp bài không còn.
    }
    // Đã gõ tiếp thì lần lưu sau quyết định thông báo.
    if (saved || !mounted || _saved != title) return;
    _saved = null;
    setState(() => _error = l10n.editorTitleNotSaved);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        AppTextField(
          label: l10n.editorTitleLabel,
          controller: _title,
          focusNode: _focus,
          error: _error,
          textInputAction: TextInputAction.done,
          onChanged: _save,
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          l10n.editorContentUnavailable,
          style: theme.textTheme.bodyMedium!.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
