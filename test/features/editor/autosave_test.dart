import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:listening_studio/features/editor/autosave.dart';

const _tick = Duration(milliseconds: 100);

void main() {
  late List<String> writes;
  late Future<bool> Function(String) write;
  late Autosave<String> autosave;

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

  testWidgets('gõ xong thì lưu một lần trong vòng 1 giây', (tester) async {
    autosave.change('AB');
    await tester.pump(const Duration(milliseconds: 900));
    autosave.change('ABC');
    expect(writes, isEmpty);
    expect(autosave.status, AutosaveStatus.pending);
    await tester.pump(_tick);
    expect(writes, ['ABC']);
    expect(autosave.status, AutosaveStatus.saved);
    await tester.pump(const Duration(seconds: 10));
    expect(writes, ['ABC']);
    autosave.dispose();
  });

  testWidgets('gõ không nghỉ: không chữ nào chờ ghi quá 1 giây', (
    tester,
  ) async {
    for (var i = 1; i <= 65; i++) {
      autosave.change('A$i');
      await tester.pump(_tick);
      // Mỗi nhịp 100 ms, nên bản đã ghi phải có chữ của 10 nhịp trước.
      final written = writes.isEmpty ? 0 : int.parse(writes.last.substring(1));
      expect(written, greaterThanOrEqualTo(i - 9), reason: 'nhịp $i');
    }
    // Gộp các lần gõ, không ghi theo từng phím.
    expect(writes.length, lessThan(10));
    autosave.dispose();
    expect(writes.last, 'A65');
  });

  testWidgets('tới hạn mà lần ghi trước chưa xong: không ghi chồng, xong thì '
      'ghi ngay chữ mới', (tester) async {
    final slow = Completer<bool>();
    write = (text) => text == 'AB' ? slow.future : Future.value(true);
    autosave.change('AB');
    await tester.pump(Autosave.delay);
    expect(writes, ['AB']);
    for (var i = 0; i < 25; i++) {
      autosave.change('AB$i');
      await tester.pump(_tick);
    }
    expect(writes, ['AB']);
    expect(autosave.status, AutosaveStatus.pending);

    slow.complete(true);
    await tester.pump();
    expect(writes, ['AB', 'AB24']);
    expect(autosave.status, AutosaveStatus.saved);
    await tester.pump(const Duration(seconds: 10));
    expect(writes, hasLength(2));
    autosave.dispose();
  });

  testWidgets('gõ tiếp sau khi lỗi thì ghi trong 1 giây, không chờ thử lại', (
    tester,
  ) async {
    write = (_) async => false;
    autosave.change('AB');
    await tester.pump(Autosave.delay);
    expect(autosave.status, AutosaveStatus.failed);
    write = (_) async => true;
    autosave.change('ABC');
    await tester.pump(Autosave.delay);
    expect(writes, ['AB', 'ABC']);
    expect(autosave.status, AutosaveStatus.saved);
    autosave.dispose();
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
