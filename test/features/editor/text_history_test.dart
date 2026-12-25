import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/features/editor/text_history.dart';

void main() {
  var now = DateTime(2025);
  late TextHistory history;

  TextEditingValue value(String text) => TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
    composing: TextRange(start: 0, end: text.length),
  );

  void type(String text, {int afterMs = 1000}) {
    now = now.add(Duration(milliseconds: afterMs));
    history.record(value(text));
  }

  setUp(() {
    history = TextHistory(const TextEditingValue(text: 'Hi'), clock: () => now);
  });

  test('hoàn tác và làm lại từng bước, dừng ở hai đầu', () {
    expect((history.canUndo, history.canRedo), (false, false));
    expect(history.undo().text, 'Hi');
    type('Hi one');
    type('Hi one two');
    expect(history.undo().text, 'Hi one');
    expect(history.undo().text, 'Hi');
    expect((history.canUndo, history.canRedo), (false, true));
    expect(history.redo().text, 'Hi one');
    expect(history.redo().text, 'Hi one two');
    expect(history.redo().text, 'Hi one two');
  });

  test('bước riêng không gộp với lần gõ ngay trước và ngay sau', () {
    type('Hi one');
    history.startStep();
    type('Hi one, imported', afterMs: 100);
    history.startStep();
    type('Hi one, imported!', afterMs: 100);
    expect(history.undo().text, 'Hi one, imported');
    expect(history.undo().text, 'Hi one');
  });

  test('gõ sát nhau là một bước, hoàn tác ngay vẫn làm lại được', () {
    type('Hi o');
    type('Hi on', afterMs: 100);
    type('Hi one', afterMs: 100);
    expect(history.undo().text, 'Hi');
    expect(history.redo().text, 'Hi one');
  });

  test('gõ rồi xoá sạch ngay vẫn lấy lại được', () {
    type('Hi one');
    type('', afterMs: 100);
    expect(history.undo().text, 'Hi one');
  });

  test('gõ sau khi hoàn tác thì bỏ nhánh cũ, không ghi đè bước đang đứng', () {
    type('Hi one');
    history.undo();
    type('Hi two', afterMs: 10);
    expect(history.canRedo, isFalse);
    expect(history.undo().text, 'Hi');
  });

  test('bỏ phần đang soạn, con trỏ luôn hợp lệ', () {
    type('Hi one');
    final undone = history.undo();
    expect(undone.selection, const TextSelection.collapsed(offset: 2));
    expect(history.redo().composing, TextRange.empty);
  });

  test('giữ số bước có hạn', () {
    for (var i = 0; i < TextHistory.maxSteps + 50; i++) {
      type('Hi ${'x' * i}');
    }
    var steps = 0;
    while (history.canUndo) {
      history.undo();
      steps++;
    }
    expect(steps, TextHistory.maxSteps - 1);
  });
}
