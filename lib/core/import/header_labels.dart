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
