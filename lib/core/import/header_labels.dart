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

/// Dòng có hai ô [a] và [b] là tiêu đề như "Speaker | Line". Cần nhận ra cả hai
/// ô, vì "Speaker" hay "Name" cũng có thể là tên nhân vật.
bool looksLikeHeader(String a, String b) {
  final first = _label(a);
  final second = _label(b);
  return _speakerLabels.contains(first) && _lineLabels.contains(second) ||
      _lineLabels.contains(first) && _speakerLabels.contains(second);
}

String _label(String cell) =>
    characterNameKey(characterNameKey(cell).replaceAll(_notLetters, ''));
