import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/app/theme/app_theme.dart';
import 'package:listening_studio/features/editor/tag_editing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:text_prep/text_prep.dart';

/// `^` là con trỏ, hoặc hai đầu đoạn chọn.
TextEditingValue _value(String marked) {
  final parts = marked.split('^');
  return TextEditingValue(
    text: parts.join(),
    selection: TextSelection(
      baseOffset: parts.first.length,
      extentOffset: parts.length == 3
          ? parts.first.length + parts[1].length
          : parts.first.length,
    ),
  );
}

String? _marked(TextEditingValue? value) {
  if (value == null) return null;
  final TextEditingValue(:text, :selection) = value;
  final end = text.substring(selection.end);
  return selection.isCollapsed
      ? '${text.substring(0, selection.end)}^$end'
      : '${text.substring(0, selection.start)}^'
            '${selection.textInside(text)}^$end';
}

void main() {
  group('chèn tag', () {
    for (final (kind, before, after) in [
      // Không chọn gì: con trỏ ở chỗ gõ tiếp.
      (TagKind.spell, 'My surname is ^', 'My surname is {spell:^}'),
      (TagKind.digits, 'a^b', 'a{digits:^}b'),
      (TagKind.say, '^', '{say:^|}'),
      (TagKind.pause, 'Wait.^ Go.', 'Wait.[pause ^2^] Go.'),
      // Bọc đoạn đang chọn, bỏ khoảng trắng hai đầu.
      (TagKind.spell, 'I am ^SMITH^.', 'I am {spell:SMITH}^.'),
      (TagKind.spell, 'I am^ SMITH ^ok', 'I am {spell:SMITH}^ ok'),
      (TagKind.digits, '^0912 345^', '{digits:0912 345}^'),
      (TagKind.say, 'I ^read^ it', 'I {say:read|^} it'),
      (TagKind.pause, 'I ^read^ it', 'I read[pause ^2^] it'),
      (TagKind.spell, 'a^  ^b', 'a  {spell:^}b'),
      // Con trỏ trong tag: tag mới nằm sau, không lồng.
      (TagKind.pause, '{spell:SM^ITH} ok', '{spell:SMITH}[pause ^2^] ok'),
      (TagKind.spell, '[pause ^2^]', '[pause 2]{spell:^}'),
      // Không bọc được.
      (TagKind.spell, 'a ^{spell:X} b^', null),
      (TagKind.digits, 'a ^b\nc^', null),
    ]) {
      test('${kind.name}: "$before"', () {
        expect(_marked(insertTag(_value(before), kind)), after);
      });
    }

    test('chọn ngược chiều cũng bọc đúng; chưa có con trỏ thì chèn cuối', () {
      const text = 'I am SMITH';
      expect(
        insertTag(
          const TextEditingValue(
            text: text,
            selection: TextSelection(baseOffset: 10, extentOffset: 5),
          ),
          TagKind.spell,
        )!.text,
        'I am {spell:SMITH}',
      );
      expect(
        insertTag(const TextEditingValue(text: text), TagKind.pause)!.text,
        'I am SMITH[pause 2]',
      );
    });
  });

  testWidgets(
    'tô màu không đổi chữ; phần bàn phím đang soạn vẫn gạch chân; tag '
    'sai gạch chân đỏ',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      const text = 'Tên là {spell:SMITH} nhé [pause 10';
      for (var start = 0; start < text.length; start++) {
        for (final end in [start + 1, start + 5, text.length]) {
          if (end > text.length) continue;
          final controller = TagTextController()
            ..value = TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: end),
              composing: TextRange(start: start, end: end),
            );
          final span = controller.buildTextSpan(
            context: context,
            withComposing: true,
          );
          expect(span.toPlainText(), text);
          var offset = 0;
          for (final child in span.children!.cast<TextSpan>()) {
            final isComposing = offset >= start && offset < end;
            final isWrong = offset >= text.indexOf('[pause');
            expect(
              child.style?.decoration == TextDecoration.underline,
              isComposing || isWrong,
            );
            if (isWrong) {
              expect(child.style!.color, Theme.of(context).colorScheme.error);
            }
            offset += child.text!.length;
          }
          controller.dispose();
        }
      }
    },
  );
}
