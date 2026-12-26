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
const dictionaryCsvName = 'tu-dien-phat-am.csv';

/// Tiêu đề ba cột và chữ "có" của cột cuối.
typedef DictionaryCsvText = ({
  String word,
  String reading,
  String matchCase,
  String yes,
});

/// Các mục đọc được trong một tệp, và số thứ tự (từ 1, như Excel hiện) của các
/// dòng bỏ qua: [broken] thiếu chữ hoặc không dùng được, [repeated] trùng từ gốc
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
  return readText(source, head);
}

ImportedDictionary parseDictionaryCsv(String text) {
  final rows = csvRows(text, isHeader: isDictionaryHeader);
  if (rows.length > maxSheetRows) {
    throw const ImportException(ImportFailure.tooManyRows);
  }
  final rules = <ReadingRule>[];
  final broken = <int>[];
  final repeated = <int>[];
  final byKey = <String, List<ReadingRule>>{};
  var isFirst = true;
  for (final (i, row) in rows.indexed) {
    String cell(int index) =>
        tidyDictionaryText(_unguard(row.elementAtOrNull(index) ?? ''));
    if (row.every((cell) => cell.trim().isEmpty)) continue;
    final rule = (word: cell(0), reading: cell(1), matchCase: isYes(cell(2)));
    final isHeader = isFirst && isDictionaryHeader(rule.word, rule.reading);
    isFirst = false;
    if (isHeader) continue;
    if (!isUsableText(rule.word) || !isUsableText(rule.reading)) {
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
