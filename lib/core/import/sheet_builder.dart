import '../../domain/character.dart';
import '../../domain/dialogue_import.dart';
import '../../domain/reading_time.dart';
import 'header_labels.dart';
import 'import_file.dart';
import 'txt_import.dart';

/// Bài dài nhất 5.000 từ nên không cần nhiều dòng hơn.
const maxSheetRows = 10000;

/// Tổng số ký tự của hai cột. Một chuỗi trong .xlsx dùng lại được ở nhiều ô, nên
/// tệp nhỏ vẫn có thể bung ra rất nhiều chữ.
const _maxSheetChars = 1024 * 1024;

/// Gom các dòng của một sheet, theo thứ tự từ trên xuống.
class SheetBuilder {
  final _rows = <ImportRow>[];
  int _chars = 0;

  /// Dòng tiêu đề cho biết cột A là lời thoại và cột B là tên.
  bool _swapped = false;

  /// [a] và [b] là chữ của cột A và B ở dòng [number], chưa chuẩn hoá.
  void add(int number, String a, String b) {
    _chars += a.length + b.length;
    if (_chars > _maxSheetChars) {
      throw const ImportException(ImportFailure.tooLarge, maxMegabytes: 1);
    }
    if (_rows.isEmpty) _swapped = isSwappedHeader(a, b);
    final (name, content) = _swapped ? (b, a) : (a, b);
    final speaker = cleanCharacterName(normalizeImportedText(name));
    final line = normalizeImportedText(content);
    if (speaker.isEmpty && line.isEmpty) return;
    if (number > maxSheetRows) {
      throw const ImportException(ImportFailure.tooManyRows);
    }
    // Excel không ghi dòng trống vào tệp.
    if (_rows.isNotEmpty) {
      for (var i = _rows.last.number + 1; i < number; i++) {
        _rows.add(ImportRow(number: i, speaker: '', line: '', wordCount: 0));
      }
    }
    _rows.add(
      ImportRow(
        number: number,
        speaker: speaker,
        line: line,
        wordCount: countLessonWords(line),
      ),
    );
  }

  /// Null khi hai cột không có chữ nào.
  ImportSheet? build(String name) => _rows.isEmpty
      ? null
      : ImportSheet(
          name: name,
          rows: _rows,
          hasHeader: looksLikeHeader(_rows.first.speaker, _rows.first.line),
        );
}
