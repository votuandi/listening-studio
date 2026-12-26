// Nguyên âm có dấu, mỗi nhóm sáu chữ theo thứ tự ngang, huyền, hỏi, ngã, sắc,
// nặng; các nhóm theo thứ tự bảng chữ cái.
const _vowels =
    'aàảãáạăằẳẵắặâầẩẫấậeèẻẽéẹêềểễếệiìỉĩíịoòỏõóọôồổỗốộơờởỡớợuùủũúụưừửữứựyỳỷỹýỵ';
const _toneCount = 6;
const _alphabet = 'aăâbcdđeêfghijklmnoôơpqrstuưvwxyz';

/// Dấu thanh rời của Unicode, ứng với vị trí trong một nhóm nguyên âm.
const _tones = {
  '\u0300': 1,
  '\u0309': 2,
  '\u0303': 3,
  '\u0301': 4,
  '\u0323': 5,
};

/// Dấu mũ, dấu trăng và dấu móc rời.
const _shapes = {
  'a\u0306': 'ă',
  'a\u0302': 'â',
  'e\u0302': 'ê',
  'o\u0302': 'ô',
  'o\u031B': 'ơ',
  'u\u031B': 'ư',
};

/// Tách một chữ thành chữ không thanh và số thứ tự của thanh.
(String, int) _split(String char) {
  final i = _vowels.indexOf(char);
  if (i < 0) return (char, 0);
  final tone = i % _toneCount;
  return (_vowels[i - tone], tone);
}

/// Đổi sang chữ thường và ghép dấu rời (chữ gõ hoặc dán từ máy Apple), để hai
/// cách mã hoá của cùng một chữ tiếng Việt so sánh bằng nhau.
String foldVietnamese(String text) {
  final chars = <String>[];
  for (final char in text.toLowerCase().split('')) {
    if (chars.isNotEmpty) {
      final (letter, tone) = _split(chars.last);
      final base = _shapes['$letter$char'];
      final mark = _tones[char];
      final index = _vowels.indexOf(base ?? letter);
      if (index >= 0 && (base != null || (mark != null && tone == 0))) {
        chars.last = _vowels[index + (mark ?? tone)];
        continue;
      }
    }
    chars.add(char);
  }
  return chars.join();
}

/// So sánh theo bảng chữ cái tiếng Việt, không phân biệt hoa thường: xét chữ
/// trước (a, ă, â, …, d, đ), giống nhau hết mới xét dấu thanh. Số xếp theo giá
/// trị nên "Unit 2" đứng trước "Unit 10". Xếp danh sách dài thì tính sẵn
/// [vietnameseSortKey] cho từng mục.
int compareVietnamese(String a, String b) =>
    compareSortKeys(vietnameseSortKey(a), vietnameseSortKey(b));

/// So hai khoá do [vietnameseSortKey] tạo ra.
int compareSortKeys(List<int> a, List<int> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    if (a[i] != b[i]) return a[i].compareTo(b[i]);
  }
  return a.length.compareTo(b.length);
}

/// Thứ hạng của từng chữ, rồi -1 (đứng trước mọi chữ, nên chuỗi ngắn hơn xếp
/// trước), rồi dấu thanh của từng chữ.
List<int> vietnameseSortKey(String text) {
  final folded = foldVietnamese(text);
  final letters = <int>[];
  final tones = <int>[];
  var i = 0;
  while (i < folded.length) {
    if (_digits.matchAsPrefix(folded, i) case final number?) {
      // Số dài hơn thì lớn hơn. Dãy số có thể dài hơn kiểu int.
      final digits = number[1]!.codeUnits;
      letters
        ..add(_digitRank)
        ..add(digits.length)
        ..addAll(digits);
      i = number.end;
      continue;
    }
    final (letter, tone) = _split(folded[i++]);
    letters.add(_rank(letter));
    tones.add(tone);
  }
  return [...letters, -1, ...tones];
}

/// Một dãy chữ số; nhóm 1 bỏ các số 0 đứng đầu.
final _digits = RegExp(r'0*(\d+)');

/// Mã của '0': số đứng đúng chỗ của chữ số trong [_rank].
const _digitRank = 0x30;

/// Dấu câu và chữ số đứng trước chữ cái, ký tự khác đứng sau.
int _rank(String char) {
  final letter = _alphabet.indexOf(char);
  if (letter >= 0) return 128 + letter;
  final code = char.codeUnitAt(0);
  return code < 128 ? code : 128 + _alphabet.length + code;
}
