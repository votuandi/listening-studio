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
/// trị nên "Unit 2" đứng trước "Unit 10".
int compareVietnamese(String a, String b) {
  final left = foldVietnamese(a);
  final right = foldVietnamese(b);
  var toneOrder = 0;
  var i = 0;
  var j = 0;
  while (i < left.length && j < right.length) {
    final leftNumber = _digits.matchAsPrefix(left, i);
    final rightNumber = _digits.matchAsPrefix(right, j);
    if (leftNumber != null && rightNumber != null) {
      final order = _compareNumbers(leftNumber[1]!, rightNumber[1]!);
      if (order != 0) return order;
      i = leftNumber.end;
      j = rightNumber.end;
      continue;
    }
    final (leftLetter, leftTone) = _split(left[i++]);
    final (rightLetter, rightTone) = _split(right[j++]);
    final order = _rank(leftLetter).compareTo(_rank(rightLetter));
    if (order != 0) return order;
    if (toneOrder == 0) toneOrder = leftTone.compareTo(rightTone);
  }
  final restOrder = (left.length - i).compareTo(right.length - j);
  return restOrder != 0 ? restOrder : toneOrder;
}

/// Một dãy chữ số; nhóm 1 bỏ các số 0 đứng đầu.
final _digits = RegExp(r'0*(\d+)');

/// So sánh dạng chuỗi vì dãy số trong tiêu đề có thể dài hơn kiểu int.
int _compareNumbers(String a, String b) =>
    a.length != b.length ? a.length.compareTo(b.length) : a.compareTo(b);

/// Dấu câu và chữ số đứng trước chữ cái, ký tự khác đứng sau.
int _rank(String char) {
  final letter = _alphabet.indexOf(char);
  if (letter >= 0) return 128 + letter;
  final code = char.codeUnitAt(0);
  return code < 128 ? code : 128 + _alphabet.length + code;
}
