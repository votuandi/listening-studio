import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tham số mà Flutter hoặc widget trong `lib/ui/` hiện hay đọc cho người dùng.
const _visibleArguments = {
  'label',
  'title',
  'subtitle',
  'message',
  'eyebrow',
  'hint',
  'helper',
  'error',
  'text',
  'tooltip',
  'semanticLabel',
  'semanticsLabel',
  'labelText',
  'hintText',
  'helperText',
  'errorText',
  'confirmLabel',
  'cancelLabel',
};

/// Tệp có chữ có dấu nhưng không hiển thị cho người dùng.
const _letterTables = {
  // Bảng chữ cái dùng để tìm và sắp xếp.
  'lib/domain/vietnamese_text.dart',
  // Tên cột để nhận ra dòng tiêu đề của file bảng tính.
  'lib/core/import/header_labels.dart',
};

final _vietnamese = RegExp(
  '[àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợ'
  'ùúủũụưừứửữựỳýỷỹỵđ]',
  caseSensitive: false,
);
final _letter = RegExp(r'\p{L}', unicode: true);

/// Chuỗi hiển thị viết cứng: chữ có dấu ở bất kỳ đâu, hoặc chuỗi có chữ cái
/// đưa thẳng vào `Text` hay một tham số hiển thị (bắt cả chữ không dấu).
/// Đọc cây cú pháp nên không vướng chú thích.
class _HardcodedStrings extends RecursiveAstVisitor<void> {
  final found = <String>[];

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) =>
      _check(node, node.value);

  @override
  void visitStringInterpolation(StringInterpolation node) {
    _check(
      node,
      node.elements.whereType<InterpolationString>().map((e) => e.value).join(),
    );
    super.visitStringInterpolation(node);
  }

  void _check(StringLiteral node, String text) {
    if (_vietnamese.hasMatch(text) ||
        (_letter.hasMatch(text) && _isVisible(node))) {
      found.add(node.toSource());
    }
  }

  bool _isVisible(StringLiteral node) {
    // Đi qua các lớp bọc như `a ? 'x' : 'y'` hay `('x')` tới tham số.
    AstNode child = node;
    var parent = node.parent;
    while (parent is ConditionalExpression ||
        parent is ParenthesizedExpression ||
        parent is AdjacentStrings ||
        parent is BinaryExpression) {
      child = parent!;
      parent = parent.parent;
    }
    if (parent is ConditionalExpression && parent.condition == child) {
      return false;
    }
    final source = parent?.toSource() ?? '';
    final name = RegExp(r'^(\w+)\s*:').firstMatch(source)?[1];
    if (name != null && _visibleArguments.contains(name)) return true;
    final call = parent is ArgumentList ? parent.parent?.toSource() ?? '' : '';
    return RegExp(r'^(const |new )?(Text|TextSpan|SelectableText|Text\.rich)\(')
        .hasMatch(call);
  }
}

List<String> hardcodedStrings(String source) {
  final visitor = _HardcodedStrings();
  parseString(content: source).unit.accept(visitor);
  return visitor.found;
}

void main() {
  test('bộ quét bắt được chuỗi viết cứng và bỏ qua phần không hiển thị', () {
    const source = r'''
// Chú thích tiếng Việt không tính.
final a = Text('Thư viện');
final b = const Text('Xem file');
final c = Field(label: 'Ten bai', key: Key('field'));
final d = Text(ok ? l10n.done : 'Xong $count');
final e = ['Đang tải'];
final f = Text(l10n.title);
final g = GoRoute(path: '/library');
final h = Text('$count / $total');
''';
    expect(hardcodedStrings(source), [
      "'Thư viện'",
      "'Xem file'",
      "'Ten bai'",
      r"'Xong $count'",
      "'Đang tải'",
    ]);
  });

  test('lib/ không có chuỗi hiển thị viết cứng', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.startsWith('lib/l10n/generated/'))
        .where((f) => !_letterTables.contains(f.path))
        .toList();
    expect(files, isNotEmpty);

    final found = {
      for (final file in files)
        if (hardcodedStrings(file.readAsStringSync()) case final strings
            when strings.isNotEmpty)
          file.path: strings,
    };
    expect(found, isEmpty, reason: 'Chuyển chuỗi vào lib/l10n/app_vi.arb');
  });
}
