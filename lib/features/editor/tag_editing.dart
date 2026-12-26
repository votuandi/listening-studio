import 'package:flutter/widgets.dart';
import 'package:text_prep/text_prep.dart';

import '../../ui/tag_text.dart';

/// Ô soạn nội dung bài: tô màu tag mà không đổi chữ, nên con trỏ và bộ gõ tiếng
/// Việt chạy như ô nhập thường.
class TagTextController extends TextEditingController {
  TagTextController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) => tagTextSpan(
    context,
    text,
    style: style,
    composing: withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty,
  );
}

/// Số giây của `[pause N]` vừa chèn.
const _defaultPause = 2;

/// Chèn tag [kind] vào [value], hoặc bọc tag quanh đoạn đang chọn. Con trỏ nằm
/// ở chỗ phải gõ tiếp; `[pause N]` nằm sau đoạn chọn, với số giây được chọn sẵn.
/// Con trỏ hoặc đoạn chọn đang ở trong một tag thì tag mới nằm sau tag đó. Null khi đoạn chọn
/// nằm trên hai dòng hoặc chạm vào tag khác, vì tag không lồng nhau được.
TextEditingValue? insertTag(TextEditingValue value, TagKind kind) {
  final TextEditingValue(:text, :selection) = value;
  var start = selection.isValid ? selection.start : text.length;
  var end = selection.isValid ? selection.end : text.length;
  final tags = parseTags(text);
  final selected = text.substring(start, end);
  // Số giây của `[pause N]` vừa chèn đang được chọn sẵn cũng là ở trong tag.
  final isInTag = tags.any((tag) => tag.start < start && end < tag.end);
  if (isInTag || selected.trim().isEmpty || kind == TagKind.pause) {
    for (final tag in tags) {
      if (tag.start < end && end < tag.end) end = tag.end;
    }
    start = end;
  } else {
    start += selected.length - selected.trimLeft().length;
    end -= selected.length - selected.trimRight().length;
    final touchesTag = tags.any((tag) => tag.start < end && start < tag.end);
    if (touchesTag || text.substring(start, end).contains(_lineBreak)) {
      return null;
    }
  }
  final content = text.substring(start, end);
  final (open, close) = switch (kind) {
    TagKind.pause => ('[pause $_defaultPause', ']'),
    TagKind.say => ('{say:$content|', '}'),
    TagKind.spell || TagKind.digits => ('{${kind.name}:$content', '}'),
  };
  final typing = start + open.length;
  return TextEditingValue(
    text: text.replaceRange(start, end, '$open$close'),
    selection: switch (kind) {
      TagKind.pause => TextSelection(
        baseOffset: typing - '$_defaultPause'.length,
        extentOffset: typing,
      ),
      // Chưa có chữ hiển thị thì gõ nó trước.
      TagKind.say when content.isEmpty => TextSelection.collapsed(
        offset: typing - 1,
      ),
      TagKind.say => TextSelection.collapsed(offset: typing),
      TagKind.spell || TagKind.digits => TextSelection.collapsed(
        offset: content.isEmpty ? typing : typing + close.length,
      ),
    },
  );
}

final _lineBreak = RegExp(r'[\r\n]');

/// Tag sai mà con trỏ đang chạm vào.
InlineTag? tagProblemAt(TextEditingValue value) {
  final caret = value.selection.extentOffset;
  return parseTags(value.text)
      .where(
        (tag) => tag.problem != null && tag.start <= caret && caret <= tag.end,
      )
      .firstOrNull;
}

/// Đặt con trỏ vào tag sai kế tiếp của [controller], hết thì quay lại tag đầu,
/// rồi cuộn tới đó. Trả về false khi không có tag nào sai.
bool showTagProblem(TextEditingController controller, FocusNode focusNode) {
  final problems = parseTags(controller.text)
      .where((tag) => tag.problem != null);
  if (problems.isEmpty) return false;
  final caret = focusNode.hasFocus ? controller.selection.extentOffset : -1;
  final tag = problems.firstWhere(
    (tag) => tag.end > caret,
    orElse: () => problems.first,
  );
  controller.selection = TextSelection.collapsed(offset: tag.end);
  focusNode.requestFocus();
  revealCaret(controller, focusNode);
  return true;
}

/// Cuộn tới con trỏ sau khi app tự đổi chữ hoặc vị trí của nó. Bàn phím mở ra
/// làm khung soạn thấp lại, nên cuộn thêm lần nữa khi khung đã đổi.
void revealCaret(TextEditingController controller, FocusNode focusNode) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final editable = focusNode.context
          ?.findAncestorStateOfType<EditableTextState>();
      if (editable == null || !editable.mounted) return;
      editable.bringIntoView(controller.selection.extent);
    });

/// Chèn tag vào ô đang soạn; false khi không chèn được.
bool applyTag(
  TextEditingController controller,
  FocusNode focusNode,
  TagKind kind,
) {
  final value = insertTag(controller.value, kind);
  if (value == null) return false;
  controller.value = value;
  focusNode.requestFocus();
  revealCaret(controller, focusNode);
  return true;
}
