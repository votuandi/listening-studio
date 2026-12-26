import 'dart:math';

import 'package:csv/csv.dart';

import '../../domain/dialogue_import.dart';
import 'header_labels.dart';
import 'sheet_builder.dart';

/// Excel ở máy dùng dấu phẩy thập phân lưu .csv bằng `;`, "Unicode Text" dùng
/// tab.
const _delimiters = [',', ';', '\t'];

/// Dòng đầu `sep=;` mà một số phần mềm ghi thêm cho Excel; Excel không hiện nó.
final _separatorLine = RegExp(
  '^sep=([,;\t])(?:\r\n|\r|\n)',
  caseSensitive: false,
);

/// Bảng trong [text] là nội dung một tệp .csv; null khi hai cột đầu không có
/// chữ nào.
ImportSheet? parseCsv(String text) {
  final builder = SheetBuilder();
  for (final (i, row) in csvRows(text, isHeader: looksLikeHeader).indexed) {
    builder.add(
      i + 1,
      row.elementAtOrNull(0) ?? '',
      row.elementAtOrNull(1) ?? '',
    );
  }
  return builder.build('');
}

/// Các dòng trong [text], kể cả dòng trống, để số dòng khớp với Excel. Dấu phân
/// cách được đoán; [isHeader] nhận ra hai ô đầu của dòng tiêu đề.
List<List<String>> csvRows(
  String text, {
  required bool Function(String a, String b) isHeader,
}) {
  final (:body, :delimiter) = detectCsv(text, isHeader: isHeader);
  return _decode(body, delimiter);
}

/// Phần bảng của [text] và dấu phân cách, xem [csvRows].
({String body, String delimiter}) detectCsv(
  String text, {
  required bool Function(String a, String b) isHeader,
}) {
  final withoutBom = text.startsWith('\uFEFF') ? text.substring(1) : text;
  final separator = _separatorLine.firstMatch(withoutBom);
  final body = withoutBom.substring(separator?.end ?? 0);
  return (
    body: body,
    delimiter: separator?[1] ?? _bestDelimiter(body, isHeader),
  );
}

List<List<String>> _decode(String text, String delimiter) => [
  for (final row in CsvDecoder(
    fieldDelimiter: delimiter,
    // Giữ dòng trống để số dòng khớp với Excel.
    skipEmptyLines: false,
  ).convert(text))
    row.cast<String>(),
];

/// Dấu phân cách là dấu đứng ngay sau ô đầu tiên, nên mỗi dòng bầu cho dấu đầu
/// tiên nằm ngoài nháy kép. Đếm dấu trong cả dòng thì sai khi lời thoại có nhiều
/// dấu phẩy. Dòng tiêu đề nhận ra được thì quyết luôn, vì hai cột có thể đảo.
String _bestDelimiter(String text, bool Function(String a, String b) isHeader) {
  final votes = {for (final delimiter in _delimiters) delimiter: 0};
  var isFirst = true;
  for (final (:record, :delimiter) in _records(text)) {
    if (delimiter == null) continue;
    if (isFirst) {
      final cells = _decode(record, delimiter).first;
      // Nháy kép hỏng thì có thể chỉ ra một ô.
      if (cells.length > 1 && isHeader(cells[0], cells[1])) {
        return delimiter;
      }
      isFirst = cells.every((cell) => cell.trim().isEmpty);
    }
    votes[delimiter] = votes[delimiter]! + 1;
  }
  final most = votes.values.reduce(max);
  // Hoà khi có tên chứa dấu phân cách khác: lấy cách đọc có nhiều dòng đủ hai
  // cột nhất.
  var best = _delimiters.first;
  var bestPairs = -1;
  for (final MapEntry(key: delimiter, value: count) in votes.entries) {
    if (count < most) continue;
    final rows = _decode(text, delimiter);
    final pairs = rows.where((row) => row.length > 1).length;
    if (pairs > bestPairs) (best, bestPairs) = (delimiter, pairs);
  }
  return best;
}

/// Các dòng của bảng kèm dấu phân cách đầu tiên nằm ngoài nháy kép. Ô trong nháy
/// kép có thể chứa dấu phân cách và xuống dòng.
Iterable<({String record, String? delimiter})> _records(String text) sync* {
  var start = 0;
  while (start < text.length) {
    var end = start;
    String? delimiter;
    var atCellStart = true;
    while (end < text.length) {
      final char = text[end];
      if (atCellStart && char == '"') {
        end = _afterQuoted(text, end);
        atCellStart = false;
        continue;
      }
      if (char == '\n' || char == '\r') break;
      if (_delimiters.contains(char)) delimiter ??= char;
      atCellStart = char == delimiter;
      end++;
    }
    yield (record: text.substring(start, end), delimiter: delimiter);
    start = end + 1;
  }
}

/// Vị trí ngay sau nháy đóng của ô mở ở [open]; `""` là một dấu nháy trong ô.
int _afterQuoted(String text, int open) {
  var close = text.indexOf('"', open + 1);
  while (close >= 0 && text.startsWith('"', close + 1)) {
    close = text.indexOf('"', close + 2);
  }
  return close < 0 ? text.length : close + 1;
}
