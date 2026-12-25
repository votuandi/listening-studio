import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/features/editor/autosave.dart';

const _tick = Duration(milliseconds: 100);

void main() {
  late List<String> writes;
  late Future<bool> Function(String) write;
  late Autosave autosave;

  setUp(() {
    writes = [];
    write = (_) async => true;
    autosave = Autosave(
      saved: 'A',
      save: (text) {
        writes.add(text);
        return write(text);
      },
    );
  });

  testWidgets('lưu một lần sau 1 giây ngừng gõ', (tester) async {
    autosave.change('AB');
    await tester.pump(const Duration(milliseconds: 900));
    autosave.change('ABC');
    await tester.pump(const Duration(milliseconds: 900));
    expect(writes, isEmpty);
    expect(autosave.status, AutosaveStatus.pending);
    await tester.pump(_tick);
    expect(writes, ['ABC']);
    expect(autosave.status, AutosaveStatus.saved);
    await tester.pump(const Duration(seconds: 10));
    expect(writes, ['ABC']);
    autosave.dispose();
  });

  testWidgets('gõ không nghỉ vẫn lưu mỗi 3 giây', (tester) async {
    for (var i = 1; i <= 65; i++) {
      autosave.change('A$i');
      await tester.pump(_tick);
    }
    expect(writes, hasLength(2));
    autosave.dispose();
    expect(writes.last, 'A65');
  });

  testWidgets('chữ gõ trong lúc đang ghi được ghi tiếp theo thứ tự', (
    tester,
  ) async {
    final first = Completer<bool>();
    write = (text) => text == 'AB' ? first.future : Future.value(true);
    autosave.change('AB');
    final flushed = autosave.flush();
    // Trả về đúng bản đã lưu trước đó khi bản khác đang được ghi.
    autosave.change('A');
    first.complete(true);
    expect(await flushed, isTrue);
    expect(writes, ['AB', 'A']);
    expect(autosave.status, AutosaveStatus.saved);
    autosave.dispose();
  });

  testWidgets('lỗi thì báo, tự thử lại và không bỏ chữ', (tester) async {
    write = (_) async => throw StateError('đầy');
    autosave.change('AB');
    expect(await autosave.flush(), isFalse);
    expect(autosave.status, AutosaveStatus.failed);
    write = (_) async => false;
    await tester.pump(Autosave.retryDelay);
    expect(writes, ['AB', 'AB']);
    expect(autosave.status, AutosaveStatus.failed);
    write = (_) async => true;
    await tester.pump(Autosave.retryDelay);
    expect(autosave.status, AutosaveStatus.saved);
    autosave.dispose();
    expect(writes, ['AB', 'AB', 'AB']);
  });

  testWidgets('đóng thì ghi nốt, lỗi cũng không để lại hẹn giờ', (
    tester,
  ) async {
    write = (_) async => false;
    autosave
      ..change('AB')
      ..dispose();
    await tester.pump();
    expect(writes, ['AB']);
  });

  testWidgets('sửa rồi trả về bản đã lưu thì không ghi', (tester) async {
    autosave
      ..change('AB')
      ..change('A');
    expect(autosave.status, AutosaveStatus.saved);
    await tester.pump(const Duration(seconds: 5));
    expect(writes, isEmpty);
    autosave.dispose();
  });
}
