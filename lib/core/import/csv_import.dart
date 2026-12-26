import 'package:csv/csv.dart';

import '../../domain/dialogue_import.dart';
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
  final withoutBom = text.startsWith('\uFEFF') ? text.substring(1) : text;
  final separator = _separatorLine.firstMatch(withoutBom);
  final body = withoutBom.substring(separator?.end ?? 0);
  final builder = SheetBuilder();
  final rows = separator == null
      ? _bestRows(body)
      : _decode(body, separator[1]!);
  for (final (i, row) in rows.indexed) {
    builder.add(
      i + 1,
      row.elementAtOrNull(0) ?? '',
      row.elementAtOrNull(1) ?? '',
    );
  }
  return builder.build('');
}

List<List<String>> _decode(String text, String delimiter) => [
  for (final row in CsvDecoder(
    fieldDelimiter: delimiter,
    // Giữ dòng trống để số dòng khớp với Excel.
    skipEmptyLines: false,
  ).convert(text))
    row.cast<String>(),
];

/// Đọc theo từng dấu phân cách rồi chọn kết quả giống bảng hội thoại nhất: nhiều
/// dòng có đủ hai cột nhất, rồi ít tên khác nhau nhất. Chỉ đếm dấu thì sai khi
/// lời thoại có nhiều dấu phẩy.
List<List<String>> _bestRows(String text) {
  var best = const <List<String>>[];
  var bestPairs = -1;
  var bestNames = 0;
  for (final delimiter in _delimiters) {
    final rows = _decode(text, delimiter);
    final pairs = rows.where((row) => row.length > 1);
    final pairCount = pairs.length;
    final nameCount = {for (final row in pairs) row.first.trim()}.length;
    if (pairCount > bestPairs ||
        (pairCount == bestPairs && nameCount < bestNames)) {
      (best, bestPairs, bestNames) = (rows, pairCount, nameCount);
    }
  }
  return best;
}
