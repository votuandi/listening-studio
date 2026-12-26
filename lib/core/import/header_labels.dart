import '../../domain/character.dart';

/// Chữ thường gặp ở dòng tiêu đề của hai cột, viết thường, có và không dấu.
const _speakerLabels = {
  'speaker', 'speakers', 'character', 'characters', 'name', 'names', //
  'role', 'person', 'nhân vật', 'nhan vat', 'tên nhân vật', 'ten nhan vat',
  'tên', 'ten', 'người nói', 'nguoi noi', 'vai',
};
const _lineLabels = {
  'line', 'lines', 'text', 'dialogue', 'dialog', 'sentence', 'sentences', //
  'content', 'script', 'utterance', 'speech', 'lời thoại', 'loi thoai',
  'câu thoại', 'cau thoai', 'nội dung', 'noi dung', 'lời', 'loi', 'câu', 'cau',
};

/// Tiêu đề của tệp từ điển phát âm.
const _wordLabels = {'word', 'words', 'từ', 'tu', 'từ gốc', 'tu goc'};
const _readingLabels = {
  'reading', 'pronunciation', 'say as', 'cách đọc', 'cach doc', //
  'đọc thành', 'doc thanh', 'phát âm', 'phat am',
};

/// Ô của cột "phân biệt hoa thường" có nghĩa là có.
const _yes = {'có', 'co', 'x', 'yes', 'y', 'true', '1'};

const _no = {'không', 'khong', 'no', 'n', 'false', '0'};

final _notLetters = RegExp(r'[^\p{L} ]', unicode: true);

/// Dòng có hai ô [a] và [b] là tiêu đề, theo thứ tự nào cũng được. Cần nhận ra
/// cả hai ô, vì "Speaker" hay "Name" cũng có thể là tên nhân vật.
bool looksLikeHeader(String a, String b) =>
    _isHeader(a, b) || isSwappedHeader(a, b);

/// Tiêu đề ghi cột lời thoại trước cột tên, như "Line | Speaker".
bool isSwappedHeader(String a, String b) => _isHeader(b, a);

bool _isHeader(String speaker, String line) =>
    _speakerLabels.contains(_label(speaker)) &&
    _lineLabels.contains(_label(line));

String _label(String cell) =>
    characterNameKey(characterNameKey(cell).replaceAll(_notLetters, ''));

bool isDictionaryHeader(String word, String reading) =>
    _wordLabels.contains(_label(word)) &&
    _readingLabels.contains(_label(reading));

bool isYes(String cell) => _yes.contains(characterNameKey(cell));
bool isNo(String cell) => _no.contains(characterNameKey(cell));
