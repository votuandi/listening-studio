import 'dart:io';
import 'dart:isolate';

import 'package:csv/csv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:text_prep/text_prep.dart' hide Pronunciation;

import '../../domain/dictionary_check.dart';
import 'csv_import.dart';
import 'header_labels.dart';
import 'import_file.dart';
import 'import_io.dart';
import 'office_file.dart';
import 'sheet_builder.dart';

const csvMimeType = 'text/csv';

/// Lớn hơn bản export của từ điển đầy: [maxDictionaryEntries] dòng, mỗi dòng
/// hai ô [maxDictionaryText] ký tự, mỗi ký tự tối đa ba byte.
const _maxFileBytes = 4 * 1024 * 1024;

const dictionaryCsvName = 'tu-dien-phat-am.csv';

/// Tiêu đề ba cột và chữ "có" của cột cuối.
typedef DictionaryCsvText = ({
  String word,
  String reading,
  String matchCase,
  String yes,
});

/// Các mục đọc được trong một tệp, và số thứ tự (từ 1, như Excel hiện) của các
/// dòng bỏ qua: [broken] thiếu chữ, sai dấu nháy kép, có
/// chữ thừa ra ngoài các cột hoặc không dùng được, [repeated] trùng từ gốc
/// với một dòng phía trên.
typedef ImportedDictionary = ({
  List<ReadingRule> rules,
  List<int> broken,
  List<int> repeated,
});

final pickDictionaryFileProvider = Provider<PickImportFile>(
  (ref) =>
      () => pickImportFile(const ['csv', 'txt']),
);

/// Nội dung tệp .csv của từ điển. Có BOM để Excel đọc đúng tiếng Việt.
String buildDictionaryCsv(List<ReadingRule> rules, DictionaryCsvText text) =>
    '\uFEFF${CsvEncoder(lineDelimiter: '\r\n').convert([
      [text.word, text.reading, text.matchCase],
      for (final rule in rules) [_guard(rule.word), _guard(rule.reading), if (rule.matchCase) text.yes else ''],
    ])}\r\n';

/// Excel chạy ô bắt đầu bằng các dấu này như công thức, nên thêm dấu nháy đơn ở
/// trước, là cách Excel ghi "ô này là chữ". Lúc đọc lại thì bỏ đi.
String _guard(String cell) => _formula.hasMatch(cell) ? "'$cell" : cell;
String _unguard(String cell) =>
    cell.startsWith("'") && _formula.hasMatch(cell.substring(1))
    ? cell.substring(1)
    : cell;
final _formula = RegExp("^'*[=+@\\-\t\r]");

/// Đọc [file] trong isolate riêng rồi xoá bản sao tạm. Ném [ImportException]
/// khi không dùng được.
Future<ImportedDictionary> readDictionaryFile(ImportFile file) =>
    Isolate.run(() => parseDictionaryCsv(readAndDelete(file, _readText)));

String _readText(File source) {
  final head = readHead(source);
  if (head.isEmpty) throw const ImportException(ImportFailure.empty);
  if (looksLikeZip(head) || looksLikeOle(head)) {
    throw const ImportException(ImportFailure.unreadable);
  }
  return readText(source, head, maxBytes: _maxFileBytes);
}

ImportedDictionary parseDictionaryCsv(String text) {
  final (:body, :delimiter) = detectCsv(text, isHeader: isDictionaryHeader);
  final rows = _strictRows(body, delimiter);
  if (rows.length > maxSheetRows) {
    throw const ImportException(ImportFailure.tooManyRows);
  }
  final rules = <ReadingRule>[];
  final broken = <int>[];
  final repeated = <int>[];
  final byKey = <String, List<ReadingRule>>{};
  var isFirst = true;
  var columns = 2;
  for (final (i, row) in rows.indexed) {
    if (row == null) {
      broken.add(i + 1);
      isFirst = false;
      continue;
    }
    String cell(int index) =>
        tidyDictionaryText(_unguard(row.elementAtOrNull(index) ?? ''));
    if (row.every((cell) => cell.trim().isEmpty)) continue;
    final rule = (word: cell(0), reading: cell(1), matchCase: isYes(cell(2)));
    final isHeader = isFirst && isDictionaryHeader(rule.word, rule.reading);
    isFirst = false;
    if (isHeader) {
      columns = row.length;
      continue;
    }
    // "Hue,Hway, City" không có nháy: lấy "Hway" là làm mất chữ của giáo viên.
    final hasExtra = row.indexed.any(
      (cell) =>
          cell.$1 >= columns &&
          cell.$2.trim().isNotEmpty &&
          !(cell.$1 == 2 && (isYes(cell.$2) || isNo(cell.$2))),
    );
    if (hasExtra || !isUsableText(rule.word) || !isUsableText(rule.reading)) {
      broken.add(i + 1);
      continue;
    }
    final same = byKey[dictionaryKey(rule.word)] ??= [];
    if (same.any((other) => sameWord(other, rule))) {
      repeated.add(i + 1);
      continue;
    }
    same.add(rule);
    rules.add(rule);
  }
  if (rules.isEmpty && broken.isEmpty) {
    throw const ImportException(ImportFailure.empty);
  }
  return (rules: rules, broken: broken, repeated: repeated);
}

/// Các dòng của bảng, null là dòng sai dấu nháy kép. Nháy kép chỉ được mở ở đầu
/// ô và đóng ở cuối ô, không kể khoảng trắng hai bên, hoặc viết đôi trong ô có
/// nháy. Dòng sai chỉ mất tới chỗ xuống dòng gần nhất, để không
/// nuốt các dòng sau. Ô trong nháy kép được phép xuống dòng.
List<List<String>?> _strictRows(String text, String delimiter) {
  final rows = <List<String>?>[];
  var start = 0;
  while (start < text.length) {
    final row = <String>[];
    var at = start;
    var isBroken = false;
    int skipSpaces(int at) {
      var end = at;
      while (end < text.length &&
          !text.startsWith(delimiter, end) &&
          !_isNewline(text, end) &&
          text[end].trim().isEmpty) {
        end++;
      }
      return end;
    }

    while (true) {
      final open = skipSpaces(at);
      if (text.startsWith('"', open)) {
        at = open;
        final close = _closingQuote(text, at);
        if (close < 0) {
          isBroken = true;
          break;
        }
        row.add(text.substring(at + 1, close).replaceAll('""', '"'));
        at = skipSpaces(close + 1);
      } else {
        final cell = at;
        while (at < text.length &&
            !text.startsWith(delimiter, at) &&
            !_isNewline(text, at)) {
          at++;
        }
        final content = text.substring(cell, at);
        if (content.contains('"')) {
          isBroken = true;
          break;
        }
        row.add(content);
      }
      if (at >= text.length || _isNewline(text, at)) break;
      if (!text.startsWith(delimiter, at)) {
        isBroken = true;
        break;
      }
      at += delimiter.length;
    }
    if (isBroken) {
      at = start;
      while (at < text.length && !_isNewline(text, at)) {
        at++;
      }
    }
    rows.add(isBroken ? null : row);
    start = text.startsWith('\r\n', at) ? at + 2 : at + 1;
  }
  return rows;
}

bool _isNewline(String text, int at) =>
    text.startsWith('\n', at) || text.startsWith('\r', at);

/// Nháy đóng của ô mở ở [open], -1 khi không có; `""` là một dấu nháy trong ô.
int _closingQuote(String text, int open) {
  var close = text.indexOf('"', open + 1);
  while (close >= 0 && text.startsWith('"', close + 1)) {
    close = text.indexOf('"', close + 2);
  }
  return close;
}
