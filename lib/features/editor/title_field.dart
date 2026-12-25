import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/project.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../ui/app_text_field.dart';

/// Ô tiêu đề của bài, tự lưu.
class TitleField extends ConsumerStatefulWidget {
  const TitleField(
    this.project, {
    this.isNew = false,
    this.autofocus = false,
    super.key,
  });

  final Project project;

  /// Bài vừa tạo: chạm vào ô thì chọn cả tiêu đề mặc định để gõ đè.
  final bool isNew;
  final bool autofocus;

  @override
  ConsumerState<TitleField> createState() => _TitleFieldState();
}

class _TitleFieldState extends ConsumerState<TitleField> {
  late final _title = TextEditingController(text: widget.project.title);
  final _focus = FocusNode();
  late bool _selectOnTap = widget.isNew && !widget.autofocus;
  late String? _saved = widget.project.title;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.isNew) _selectAll();
    if (widget.autofocus) _focus.requestFocus();
  }

  @override
  void dispose() {
    _title.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _selectAll() => _title.selection = TextSelection(
    baseOffset: 0,
    extentOffset: _title.text.length,
  );

  void _onTap() {
    if (!_selectOnTap) return;
    _selectOnTap = false;
    _selectAll();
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
  Widget build(BuildContext context) => AppTextField(
    label: AppLocalizations.of(context).editorTitleLabel,
    controller: _title,
    focusNode: _focus,
    error: _error,
    textInputAction: TextInputAction.done,
    onChanged: _save,
    onTap: _onTap,
  );
}
